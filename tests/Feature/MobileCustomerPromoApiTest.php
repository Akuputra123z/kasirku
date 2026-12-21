<?php

use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\Transaction;
use App\Models\TransactionDetail;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

it('manages customers, customer transactions, and promos via mobile api', function () {
    $tenant = Tenant::factory()->create([
        'name' => 'Mejakas Coffee',
        'subscription_status' => 'active',
    ]);

    $user = User::factory()->storeOwner($tenant)->create();
    Sanctum::actingAs($user);

    // 1. Customer CRUD
    $createdCustomer = $this->postJson('/api/v1/customers', [
        'name' => 'Budi Santoso',
        'phone' => '081234567890',
        'email' => 'budi@example.com',
        'address' => 'Jl. Merdeka No. 1',
    ])->assertCreated()
        ->assertJsonPath('customer.name', 'Budi Santoso');

    $customerId = $createdCustomer->json('customer.id');

    $this->getJson('/api/v1/customers?search=Budi')
        ->assertOk()
        ->assertJsonCount(1, 'customers')
        ->assertJsonPath('customers.0.id', $customerId);

    $this->putJson("/api/v1/customers/{$customerId}", [
        'name' => 'Budi Wijaya',
        'phone' => '081299998888',
    ])->assertOk()
        ->assertJsonPath('customer.name', 'Budi Wijaya');

    $pm = PaymentMethod::create([
        'tenant_id' => $tenant->id,
        'name' => 'Tunai',
        'type' => 'cash',
        'is_active' => true,
    ]);
    $product = Product::factory()->create([
        'tenant_id' => $tenant->id,
        'name' => 'Kopi Susu',
        'price' => 20000,
    ]);
    $trx = Transaction::create([
        'tenant_id' => $tenant->id,
        'transaction_code' => 'TRX-CUST-001',
        'user_id' => $user->id,
        'customer_id' => $customerId,
        'payment_method_id' => $pm->id,
        'subtotal_amount' => 20000,
        'discount_amount' => 0,
        'tax_amount' => 0,
        'total_amount' => 20000,
        'paid_amount' => 20000,
        'change_amount' => 0,
        'status' => 'completed',
    ]);
    TransactionDetail::create([
        'tenant_id' => $tenant->id,
        'transaction_id' => $trx->id,
        'product_id' => $product->id,
        'product_name' => 'Kopi Susu',
        'variant_name' => 'Large',
        'quantity' => 1,
        'price' => 20000,
        'subtotal' => 20000,
    ]);

    $this->getJson("/api/v1/customers/transactions?customer_id={$customerId}")
        ->assertOk()
        ->assertJsonCount(1, 'transactions')
        ->assertJsonPath('transactions.0.items.0.product_name', 'Kopi Susu')
        ->assertJsonPath('transactions.0.items.0.variant_name', 'Large');

    $this->deleteJson("/api/v1/customers/{$customerId}")
        ->assertOk();

    // 2. Promo CRUD
    $createdPromo = $this->postJson('/api/v1/promos', [
        'code' => 'hemat20',
        'name' => 'Diskon Akhir Pekan',
        'type' => 'percentage',
        'value' => 20,
        'min_order_amount' => 50000,
        'max_discount' => 25000,
        'is_active' => true,
    ])->assertCreated()
        ->assertJsonPath('promo.code', 'HEMAT20')
        ->assertJsonPath('promo.value', 20);

    $promoId = $createdPromo->json('promo.id');

    $this->getJson('/api/v1/promos?search=HEMAT')
        ->assertOk()
        ->assertJsonCount(1, 'promos');

    $this->putJson("/api/v1/promos/{$promoId}", [
        'is_active' => false,
    ])->assertOk()
        ->assertJsonPath('promo.is_active', false);

    $this->deleteJson("/api/v1/promos/{$promoId}")
        ->assertOk();
});
