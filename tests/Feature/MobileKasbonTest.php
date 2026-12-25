<?php

use App\Models\Category;
use App\Models\Customer;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\Shift;
use App\Models\StoreCustomer;
use App\Models\Tenant;
use App\Models\User;
use Laravel\Sanctum\Sanctum;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\PermissionRegistrar;

it('supports Kasbon checkout with DP, customer receivable balance, and atomic installment payments', function () {
    app(PermissionRegistrar::class)->forgetCachedPermissions();

    $tenant = Tenant::factory()->create([
        'name' => 'Warung Kasbon Sejahtera',
        'subscription_status' => 'active',
    ]);
    Permission::firstOrCreate(['name' => 'manage-pos', 'guard_name' => 'web']);
    $owner = User::factory()->storeOwner($tenant)->create();
    $owner->givePermissionTo('manage-pos');
    Sanctum::actingAs($owner);

    $category = Category::factory()->create([
        'tenant_id' => $tenant->id,
        'name' => 'Sembako',
    ]);

    $cashMethod = PaymentMethod::create([
        'tenant_id' => $tenant->id,
        'name' => 'Tunai',
        'type' => 'cash',
        'is_active' => true,
    ]);

    $product = Product::create([
        'tenant_id' => $tenant->id,
        'category_id' => $category->id,
        'name' => 'Beras 5kg',
        'sku' => 'BRS-05',
        'price' => 75000,
        'cost_price' => 65000,
        'stock' => 10,
        'status' => 'active',
    ]);

    $customer = Customer::create([
        'name' => 'Pak Budi',
        'phone' => '08123456789',
    ]);
    StoreCustomer::create([
        'tenant_id' => $tenant->id,
        'customer_id' => $customer->id,
        'loyalty_points' => 0,
    ]);

    Shift::create([
        'tenant_id' => $tenant->id,
        'user_id' => $owner->id,
        'start_time' => now(),
        'starting_cash' => 100000,
    ]);

    // 1. Kasbon tanpa pelanggan harus ditolak (422)
    $this->postJson('/api/v1/pos/transactions', [
        'items' => [['product_id' => $product->id, 'quantity' => 1]],
        'paid_amount' => 0,
        'payment_method_id' => $cashMethod->id,
        'is_kasbon' => true,
    ])->assertStatus(422);

    // 2. Kasbon dengan pelanggan + DP Rp 25.000 (sisa Rp 50.000)
    $this->postJson('/api/v1/pos/transactions', [
        'items' => [['product_id' => $product->id, 'quantity' => 1]],
        'paid_amount' => 25000,
        'payment_method_id' => $cashMethod->id,
        'customer_id' => $customer->id,
        'is_kasbon' => true,
        'kasbon_notes' => 'Bayar akhir bulan',
    ])->assertCreated();

    // 3. Daftar pelanggan menampilkan receivable_balance = 50.000 & total_receivables = 50.000
    $this->getJson('/api/v1/customers')
        ->assertOk()
        ->assertJsonPath('total_receivables', 50000)
        ->assertJsonPath('customers.0.receivable_balance', 50000)
        ->assertJsonPath('customers.0.open_receivables_count', 1);

    // 4. Detail kasbon pelanggan
    $recRes = $this->getJson("/api/v1/customers/{$customer->id}/receivables")
        ->assertOk()
        ->assertJsonPath('receivable_balance', 50000)
        ->assertJsonPath('receivables.0.status', 'partial');

    $receivableId = $recRes->json('receivables.0.id');

    // 5. Bayar melebihi sisa -> ditolak 422
    $this->postJson("/api/v1/customers/receivables/{$receivableId}/pay", [
        'amount' => 60000,
        'payment_method' => 'Tunai',
    ])->assertStatus(422);

    // 6. Bayar cicilan Rp 20.000 -> sisa 30.000 (status partial)
    $this->postJson("/api/v1/customers/receivables/{$receivableId}/pay", [
        'amount' => 20000,
        'payment_method' => 'Tunai',
    ])->assertOk()
        ->assertJsonPath('receivable.remaining_amount', 30000)
        ->assertJsonPath('receivable.status', 'partial');

    // 7. Lunasi sisa Rp 30.000 -> status paid, remaining 0
    $this->postJson("/api/v1/customers/receivables/{$receivableId}/pay", [
        'amount' => 30000,
        'payment_method' => 'Transfer',
    ])->assertOk()
        ->assertJsonPath('receivable.remaining_amount', 0)
        ->assertJsonPath('receivable.status', 'paid');

    // 8. Bayar lagi setelah lunas -> ditolak 422
    $this->postJson("/api/v1/customers/receivables/{$receivableId}/pay", [
        'amount' => 5000,
    ])->assertStatus(422);
});
