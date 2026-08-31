<?php

use App\Models\FlashSale;
use App\Models\FlashSaleItem;
use App\Models\Order;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;

beforeEach(function () {
    $this->tenant = Tenant::factory()->create();
    app()->instance('current.tenant', $this->tenant);

    $this->otherTenant = Tenant::factory()->create();

    $this->product = Product::factory()->create([
        'tenant_id' => $this->tenant->id,
        'name' => 'Produk Flash',
        'price' => 20000,
        'online_price' => 20000,
        'stock_online' => 100,
        'visible_online' => true,
    ]);

    $this->flashSale = FlashSale::factory()->create(['tenant_id' => $this->tenant->id]);
    $this->item = FlashSaleItem::factory()->create([
        'tenant_id' => $this->tenant->id,
        'flash_sale_id' => $this->flashSale->id,
        'product_id' => $this->product->id,
        'flash_price' => 15000,
        'stock_limit' => 5,
        'sold_count' => 0,
        'max_per_customer' => 2,
    ]);

    $this->user = User::factory()->create();
});

afterEach(function () {
    app()->forgetInstance('current.tenant');
});

function makeOrder(User $user, Tenant $tenant): Order
{
    return Order::create([
        'user_id' => $user->id,
        'tenant_id' => $tenant->id,
        'order_number' => 'ORD-'.str()->random(8),
        'status' => 'pending',
        'subtotal' => 15000,
        'shipping_cost' => 10000,
        'total' => 25000,
        'payment_status' => 'unpaid',
        'recipient_name' => $user->name,
        'recipient_phone' => '08123456789',
        'shipping_address' => 'Jl. Test No. 1',
    ]);
}

test('scope active hanya mengembalikan flash sale yang sedang berjalan', function () {
    $upcoming = FlashSale::factory()->upcoming()->create(['tenant_id' => $this->tenant->id]);
    $ended = FlashSale::factory()->ended()->create(['tenant_id' => $this->tenant->id]);
    $unpublished = FlashSale::factory()->unpublished()->create(['tenant_id' => $this->tenant->id]);

    $active = FlashSale::active()->pluck('id');

    expect($active)->toContain($this->flashSale->id)
        ->not->toContain($upcoming->id)
        ->not->toContain($ended->id)
        ->not->toContain($unpublished->id);
});

test('isRunning mengikuti jadwal dan status publikasi', function () {
    expect($this->flashSale->isRunning())->toBeTrue();

    $this->flashSale->update(['ends_at' => now()->subMinute()]);
    expect($this->flashSale->fresh()->isRunning())->toBeFalse();

    $this->flashSale->update(['ends_at' => now()->addHour(), 'is_published' => false]);
    expect($this->flashSale->fresh()->isRunning())->toBeFalse();
});

test('remaining_stock menghitung sisa kuota flash sale', function () {
    $this->item->update(['sold_count' => 3]);

    expect($this->item->fresh()->remaining_stock)->toBe(2);

    $this->item->update(['sold_count' => 7]);
    expect($this->item->fresh()->remaining_stock)->toBe(0);
});

test('purchase mencatat pembelian dan meng-increment sold_count secara atomik', function () {
    $order = makeOrder($this->user, $this->tenant);

    $result = $this->item->purchase($order, $this->user, 2);

    expect($result)->toBeTrue();
    expect($this->item->fresh()->sold_count)->toBe(2);

    $this->assertDatabaseHas('flash_sale_purchases', [
        'tenant_id' => $this->tenant->id,
        'flash_sale_item_id' => $this->item->id,
        'order_id' => $order->id,
        'user_id' => $this->user->id,
        'quantity' => 2,
        'unit_price' => 15000,
    ]);
});

test('purchase ditolak saat kuota stok flash habis', function () {
    $this->item->update(['sold_count' => 4]);

    $result = $this->item->purchase(makeOrder($this->user, $this->tenant), $this->user, 2);

    expect($result)->toBeFalse();
    expect($this->item->fresh()->sold_count)->toBe(4);
    $this->assertDatabaseCount('flash_sale_purchases', 0);
});

test('purchase ditolak saat melebihi batas per pelanggan', function () {
    $order = makeOrder($this->user, $this->tenant);
    $this->item->purchase($order, $this->user, 2);

    $result = $this->item->purchase(makeOrder($this->user, $this->tenant), $this->user, 1);

    expect($result)->toBeFalse();
    expect($this->item->fresh()->sold_count)->toBe(2);
});

test('purchase ditolak saat flash sale belum berjalan', function () {
    $this->flashSale->update(['starts_at' => now()->addHour()]);

    $result = $this->item->purchase(makeOrder($this->user, $this->tenant), $this->user, 1);

    expect($result)->toBeFalse();
    $this->assertDatabaseCount('flash_sale_purchases', 0);
});

test('purchase ditolak untuk quantity kurang dari satu', function () {
    $result = $this->item->purchase(makeOrder($this->user, $this->tenant), $this->user, 0);

    expect($result)->toBeFalse();
});

test('flash sale tidak terisolasi karena central', function () {
    $otherSale = FlashSale::factory()->create(['tenant_id' => $this->otherTenant->id]);

    $ids = FlashSale::pluck('id');

    expect($ids)->toContain($this->flashSale->id)
        ->toContain($otherSale->id);
});

test('unique flash_sale_items mencegah produk ganda dalam satu sesi', function () {
    $product = Product::factory()->create(['tenant_id' => $this->tenant->id]);

    FlashSaleItem::create([
        'tenant_id' => $this->tenant->id,
        'flash_sale_id' => $this->flashSale->id,
        'product_id' => $product->id,
        'flash_price' => 12000,
        'max_per_customer' => 1,
    ]);

    $violated = false;

    try {
        FlashSaleItem::create([
            'tenant_id' => $this->tenant->id,
            'flash_sale_id' => $this->flashSale->id,
            'product_id' => $product->id,
            'flash_price' => 12000,
            'max_per_customer' => 1,
        ]);
    } catch (Throwable) {
        $violated = true;
    }

    expect($violated)->toBeTrue();
});

test('marketplace landing page renders active flash sale data', function () {
    // Make sure current tenant is active and products are visible online
    $this->tenant->update(['subscription_status' => 'active']);
    $this->product->update(['visible_online' => true]);

    $response = $this->get(route('home'));

    $response->assertStatus(200);
    $response->assertInertia(fn ($page) => $page
        ->component('marketplace/landing')
        ->has('flashSale')
        ->where('flashSale', function ($sale) {
            expect($sale['id'])->toBe($this->flashSale->id);
            expect($sale['name'])->toBe($this->flashSale->name);
            expect($sale['items'])->toHaveCount(1);
            expect($sale['items'][0]['product']['name'])->toBe($this->product->name);
            return true;
        })
    );
});

test('marketplace landing page returns null for flashSale if none active', function () {
    // End the active flash sale
    $this->flashSale->update(['ends_at' => now()->subMinute()]);

    $response = $this->get(route('home'));

    $response->assertStatus(200);
    $response->assertInertia(fn ($page) => $page
        ->component('marketplace/landing')
        ->where('flashSale', null)
    );
});
