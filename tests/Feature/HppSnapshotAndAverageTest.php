<?php

use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\PurchaseOrder;
use App\Models\PurchaseOrderDetail;
use App\Models\Shift;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use App\Services\HppService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;

uses(RefreshDatabase::class);

test('HppService calculates Moving Weighted Average accurately', function () {
    // 10 pcs @ 8.000 + 10 pcs @ 10.000 = 20 pcs @ 9.000
    expect(HppService::calculateMovingAverage(10, 8000, 10, 10000))->toBe(9000.0);

    // 5 pcs @ 12.000 + 15 pcs @ 16.000 = 20 pcs @ 15.000
    expect(HppService::calculateMovingAverage(5, 12000, 15, 16000))->toBe(15000.0);

    // Stok lama 0 -> langsung pakai harga beli baru
    expect(HppService::calculateMovingAverage(0, 8000, 10, 11500))->toBe(11500.0);

    // Harga beli baru 0 -> pertahankan HPP lama
    expect(HppService::calculateMovingAverage(10, 8000, 5, 0))->toBe(8000.0);
});

test('POS checkout snapshots immutable cost_price so future cost changes do not alter past profit', function () {
    $tenant = Tenant::create([
        'name' => 'Toko HPP Akurat',
        'slug' => 'toko-hpp-'.uniqid(),
        'subscription_status' => 'active',
    ]);

    $owner = User::factory()->create();
    TenantUser::create([
        'tenant_id' => $tenant->id,
        'user_id' => $owner->id,
        'role' => 'owner',
        'is_active' => true,
    ]);

    $staff = User::factory()->create();
    TenantUser::create([
        'tenant_id' => $tenant->id,
        'user_id' => $staff->id,
        'role' => 'staff',
        'is_active' => true,
    ]);

    app()->instance('current.tenant', $tenant);
    config()->set('permission.cache.key', 'spatie.permission.cache.'.$tenant->id);
    (new \Database\Seeders\RoleAndPermissionSeeder)->run($tenant->id);
    $ownerRole = \Spatie\Permission\Models\Role::where('guard_name', 'web')
        ->where('tenant_id', $tenant->id)
        ->where('name', 'admin')
        ->first();
    if ($ownerRole) {
        $owner->assignRole($ownerRole);
    }
    app(\Spatie\Permission\PermissionRegistrar::class)->forgetCachedPermissions();
    $owner->givePermissionTo('manage-pos');

    $product = Product::create([
        'tenant_id' => $tenant->id,
        'name' => 'Kopi Susu',
        'sku' => 'KOP-'.uniqid(),
        'price' => 20000,
        'cost_price' => 8000,
        'stock' => 20,
        'status' => 'active',
    ]);

    $method = PaymentMethod::create([
        'tenant_id' => $tenant->id,
        'name' => 'Tunai',
        'type' => 'cash',
        'is_active' => true,
    ]);

    Shift::create([
        'tenant_id' => $tenant->id,
        'user_id' => $owner->id,
        'start_time' => now(),
        'starting_cash' => 100000,
    ]);

    // 1. Owner checkout 2 pcs saat modal Rp 8.000
    Sanctum::actingAs($owner);
    $this->postJson('/api/v1/pos/transactions', [
        'payment_method_id' => $method->id,
        'paid_amount' => 40000,
        'items' => [
            ['product_id' => $product->id, 'quantity' => 2],
        ],
    ])->assertCreated();

    $this->assertDatabaseHas('transaction_details', [
        'product_id' => $product->id,
        'quantity' => 2,
        'cost_price' => 8000.00,
    ]);

    // 2. Harga modal produk naik drastis ke Rp 15.000 setelah transaksi
    $product->update(['cost_price' => 15000]);

    // 3. Laporan Owner tetap mencatat HPP historis = 2 x 8.000 = 16.000 (Laba Kotor = 24.000, Margin = 60%)
    $this->getJson('/api/v1/reports?period=today')
        ->assertOk()
        ->assertJsonPath('can_view_hpp', true)
        ->assertJsonPath('summary.total_revenue', 40000)
        ->assertJsonPath('summary.total_cogs', 16000)
        ->assertJsonPath('summary.gross_profit', 24000)
        ->assertJsonPath('summary.gross_margin_pct', 60);

    // 4. Role Staff/Kasir tidak boleh melihat HPP & Laba (RBAC)
    Sanctum::actingAs($staff);
    $this->getJson('/api/v1/reports?period=today')
        ->assertOk()
        ->assertJsonPath('can_view_hpp', false)
        ->assertJsonPath('summary.total_cogs', null)
        ->assertJsonPath('summary.gross_profit', null)
        ->assertJsonPath('summary.net_profit', null);
});
