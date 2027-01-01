<?php

use App\Models\Product;
use App\Models\StockMovement;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;

uses(RefreshDatabase::class);

test('catalog product supports unit, variants with auto-synced parent stock, and detail show endpoint', function () {
    $tenant = Tenant::create([
        'name' => 'Kedai Varian',
        'slug' => 'kedai-varian-'.uniqid(),
        'business_category' => 'fnb',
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

    Sanctum::actingAs($owner);

    // 1. Create product with unit "cup" and 2 variants (stocks 12 + 8 => parent stock auto-synced to 20)
    $res = $this->postJson('/api/v1/catalog/products', [
        'name' => 'Es Kopi Susu',
        'price' => 18000,
        'cost_price' => 7500,
        'stock' => 0,
        'unit' => 'cup',
        'variants' => [
            ['name' => 'Regular', 'additional_price' => 0, 'stock' => 12, 'sku' => 'KOP-REG'],
            ['name' => 'Large', 'additional_price' => 4000, 'stock' => 8, 'sku' => 'KOP-LRG'],
        ],
    ])->assertCreated()
        ->assertJsonPath('product.unit', 'cup')
        ->assertJsonPath('product.stock', 20)
        ->assertJsonCount(2, 'product.variants');

    $productId = $res->json('product.id');

    StockMovement::create([
        'tenant_id' => $tenant->id,
        'product_id' => $productId,
        'user_id' => $owner->id,
        'type' => 'in',
        'quantity' => 20,
        'stock_before' => 0,
        'stock_after' => 20,
        'reason' => 'initial_stock',
        'notes' => 'Stok awal kedai',
    ]);

    // 2. Owner views product detail -> sees HPP, variants, unit, and stock_movements
    $this->getJson("/api/v1/catalog/products/{$productId}")
        ->assertOk()
        ->assertJsonPath('can_view_hpp', true)
        ->assertJsonPath('product.cost_price', 7500)
        ->assertJsonPath('product.unit', 'cup')
        ->assertJsonCount(2, 'product.variants')
        ->assertJsonCount(1, 'stock_movements');

    // 3. Staff views product detail -> cost_price is masked to 0
    Sanctum::actingAs($staff);
    $this->getJson("/api/v1/catalog/products/{$productId}")
        ->assertOk()
        ->assertJsonPath('can_view_hpp', false)
        ->assertJsonPath('product.cost_price', 0);

    // 4. Owner updates variants -> parent stock re-syncs
    Sanctum::actingAs($owner);
    $this->putJson("/api/v1/catalog/products/{$productId}", [
        'name' => 'Es Kopi Susu Gula Aren',
        'price' => 19000,
        'cost_price' => 8000,
        'stock' => 0,
        'unit' => 'gelas',
        'variants' => [
            ['name' => 'Regular', 'additional_price' => 0, 'stock' => 15],
        ],
    ])->assertOk()
        ->assertJsonPath('product.unit', 'gelas')
        ->assertJsonPath('product.stock', 15)
        ->assertJsonCount(1, 'product.variants');

    // 5. Soft-delete product then re-create with exact same name & barcode (must NOT 500 on slug/barcode unique)
    $this->putJson("/api/v1/catalog/products/{$productId}", [
        'name' => 'Es Kopi Susu Gula Aren',
        'barcode' => '8991234567890',
        'price' => 19000,
        'stock' => 15,
        'unit' => 'gelas',
    ])->assertOk();

    $this->deleteJson("/api/v1/catalog/products/{$productId}")->assertOk();

    $recreated = $this->postJson('/api/v1/catalog/products', [
        'name' => 'Es Kopi Susu Gula Aren',
        'barcode' => '8991234567890',
        'price' => 20000,
        'stock' => 10,
        'unit' => 'gelas',
    ])->assertCreated()
        ->assertJsonPath('product.barcode', '8991234567890');

    expect($recreated->json('product.id'))->not->toBe($productId);

    // 6. Duplicate active barcode returns clean 422 (not 500)
    $this->postJson('/api/v1/catalog/products', [
        'name' => 'Produk Lain',
        'barcode' => '8991234567890',
        'price' => 10000,
        'stock' => 5,
        'unit' => 'pcs',
    ])->assertUnprocessable();
});
