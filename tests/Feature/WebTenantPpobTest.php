<?php

use App\Models\PpobProduct;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;

uses(RefreshDatabase::class);

it('renders web store PPOB page and processes wallet purchase with platform margin', function () {
    config([
        'digiflazz.username' => 'central-user',
        'digiflazz.production_key' => 'prod-key',
        'digiflazz.development' => false,
        'digiflazz.platform_margin_free' => 400,
        'digiflazz.platform_margin_pro' => 200,
    ]);

    $tenant = Tenant::create([
        'name' => 'Toko Web PPOB',
        'slug' => 'toko-web-ppob',
        'email' => 'webppob@example.com',
        'status' => 'active',
        'ppob_balance' => 100000,
        'settings' => [
            'digiflazz' => ['markup_amount' => 1500],
        ],
    ]);

    $user = User::factory()->create([
        'email_verified_at' => now(),
    ]);

    TenantUser::create([
        'tenant_id' => $tenant->id,
        'user_id' => $user->id,
        'role' => 'owner',
        'is_primary' => true,
    ]);

    PpobProduct::create([
        'buyer_sku_code' => 'pln20',
        'product_name' => 'PLN 20.000',
        'category' => 'PLN',
        'brand' => 'PLN',
        'type' => 'Umum',
        'seller_price' => 20100,
        'buyer_price' => 20500,
        'is_active' => true,
    ]);

    $this->actingAs($user)
        ->get('/store-ppob')
        ->assertOk();

    $this->actingAs($user)
        ->getJson('/store-ppob/products')
        ->assertOk()
        ->assertJsonPath('markup_amount', 1500)
        ->assertJsonPath('products.0.seller_price', 20500)
        ->assertJsonPath('products.0.selling_price', 22000);

    Http::fake([
        'https://api.digiflazz.com/v1/transaction' => Http::response([
            'data' => [
                'ref_id' => 'PPOB-WEB-1',
                'status' => 'Sukses',
                'sn' => '1234-5678-9012-3456-7890/DARWATI.D/R1/1300VA',
                'message' => 'Transaksi Sukses',
            ],
        ], 200),
    ]);

    $this->actingAs($user)
        ->postJson('/store-ppob/purchase', [
            'buyer_sku_code' => 'pln20',
            'customer_no' => '32121533296',
            'customer_name' => 'DARWATI.D',
            'payment_method' => 'Tunai',
            'idempotency_key' => 'web-idem-001',
        ])
        ->assertCreated()
        ->assertJsonPath('wallet_balance', 79500)
        ->assertJsonPath('transaction.digiflazz_status', 'Sukses');
});
