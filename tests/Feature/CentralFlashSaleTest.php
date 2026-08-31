<?php

use App\Models\AppSetting;
use App\Models\Brand;
use App\Models\Category;
use App\Models\FlashSale;
use App\Models\FlashSaleItem;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\PermissionRegistrar;

beforeEach(function () {
    app(PermissionRegistrar::class)->forgetCachedPermissions();

    AppSetting::set('subscription_enabled', '1');

    // Central admin setup
    $this->admin = User::factory()->create();
    Permission::firstOrCreate(['name' => 'manage-tenants', 'guard_name' => 'web']);
    $this->admin->givePermissionTo('manage-tenants');

    // Tenant setup
    $this->tenant = Tenant::factory()->create();
    $this->tenantUser = User::factory()->storeOwner($this->tenant)->create();
    Permission::firstOrCreate(['name' => 'manage-products', 'guard_name' => 'web']);
    $this->tenantUser->givePermissionTo('manage-products');

    $this->category = Category::factory()->create(['tenant_id' => $this->tenant->id]);
    
    // Product setup (active & visible online)
    $this->product = Product::factory()->create([
        'tenant_id' => $this->tenant->id,
        'category_id' => $this->category->id,
        'name' => 'Kopi Hitam',
        'price' => 15000,
        'status' => 'active',
        'visible_online' => true,
    ]);
});

/* ─── Super Admin Tests ─── */

test('super admin can view flash sale events index', function () {
    $response = $this->actingAs($this->admin)->get(route('admin.flash-sales.index'));
    $response->assertStatus(200);
});

test('super admin can create central flash sale event', function () {
    $response = $this->actingAs($this->admin)->post(route('admin.flash-sales.store'), [
        'name' => 'Central Promo 12.12',
        'description' => 'Diskon akhir tahun',
        'starts_at' => now()->addDay()->toDateTimeString(),
        'ends_at' => now()->addDay()->addHours(2)->toDateTimeString(),
        'is_published' => true,
    ]);

    $response->assertRedirect();
    
    $this->assertDatabaseHas('flash_sales', [
        'tenant_id' => null, // Central event
        'name' => 'Central Promo 12.12',
    ]);
});

/* ─── Tenant Registration Tests ─── */

test('tenant can view central events and register product', function () {
    // Create central event first
    $event = FlashSale::create([
        'tenant_id' => null,
        'name' => 'Global Promo',
        'starts_at' => now()->addDay(),
        'ends_at' => now()->addDay()->addHours(2),
        'is_published' => true,
    ]);

    // View tenant portal page
    $response = $this->actingAs($this->tenantUser)->get(route('flash-sales.index'));
    $response->assertStatus(200);

    // Register product to central event
    $response = $this->actingAs($this->tenantUser)->post(route('flash-sales.register'), [
        'flash_sale_id' => $event->id,
        'product_id' => $this->product->id,
        'flash_price' => 10000, // Regular is 15000
        'stock_limit' => 10,
        'max_per_customer' => 2,
    ]);

    $response->assertRedirect();
    
    $this->assertDatabaseHas('flash_sale_items', [
        'tenant_id' => $this->tenant->id,
        'flash_sale_id' => $event->id,
        'product_id' => $this->product->id,
        'flash_price' => 10000,
        'stock_limit' => 10,
    ]);
});

test('tenant registration fails if price is higher than regular price', function () {
    $event = FlashSale::create([
        'tenant_id' => null,
        'name' => 'Global Promo',
        'starts_at' => now()->addDay(),
        'ends_at' => now()->addDay()->addHours(2),
        'is_published' => true,
    ]);

    // Register with 16000 (regular price is 15000)
    $response = $this->actingAs($this->tenantUser)->post(route('flash-sales.register'), [
        'flash_sale_id' => $event->id,
        'product_id' => $this->product->id,
        'flash_price' => 16000,
        'stock_limit' => 10,
        'max_per_customer' => 2,
    ]);

    $response->assertSessionHasErrors(['flash_price']);
});

test('tenant registration fails for products of other tenants', function () {
    $event = FlashSale::create([
        'tenant_id' => null,
        'name' => 'Global Promo',
        'starts_at' => now()->addDay(),
        'ends_at' => now()->addDay()->addHours(2),
        'is_published' => true,
    ]);

    // Create product owned by other tenant with proper tenant Category
    $otherTenant = Tenant::factory()->create();
    $otherCategory = Category::factory()->create(['tenant_id' => $otherTenant->id]);
    $otherProduct = Product::factory()->create([
        'tenant_id' => $otherTenant->id,
        'category_id' => $otherCategory->id,
        'price' => 15000,
        'status' => 'active',
        'visible_online' => true,
    ]);

    $response = $this->actingAs($this->tenantUser)->post(route('flash-sales.register'), [
        'flash_sale_id' => $event->id,
        'product_id' => $otherProduct->id,
        'flash_price' => 10000,
        'stock_limit' => 10,
        'max_per_customer' => 2,
    ]);

    $response->assertSessionHasErrors(['product_id']);
});
