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

it('rounds store PPOB selling price upward to Rp 500 or Rp 1000 cleanly', function () {
    $wallet = app(\App\Services\PpobWalletService::class);

    // 52.250 + 1.500 = 53.750 -> Rp 54.000 (profit toko 1.750)
    $r500 = $wallet->calculateStoreSellingPrice(52250, 1500, 500);
    expect($r500['selling_price'])->toBe(54000.0)
        ->and($r500['effective_markup'])->toBe(1750.0);

    // 6.455 + 1.500 = 7.955 -> Rp 8.000
    $rSmall = $wallet->calculateStoreSellingPrice(6455, 1500, 500);
    expect($rSmall['selling_price'])->toBe(8000.0);

    // 102.235 + 1.500 = 103.735 -> Rp 104.000 (kelipatan 1000)
    $r1000 = $wallet->calculateStoreSellingPrice(102235, 1500, 1000);
    expect($r1000['selling_price'])->toBe(104000.0);

    // Tanpa pembulatan (0) -> tepat 53.750
    $rExact = $wallet->calculateStoreSellingPrice(52250, 1500, 0);
    expect($rExact['selling_price'])->toBe(53750.0)
        ->and($rExact['effective_markup'])->toBe(1500.0);
});

it('supports web store PPOB postpaid inquiry-bill with auth and validation', function () {
    config([
        'digiflazz.username' => 'central-user',
        'digiflazz.production_key' => 'prod-key',
        'digiflazz.development' => false,
        'digiflazz.platform_margin_free' => 400,
        'digiflazz.platform_margin_pro' => 200,
    ]);

    // Guest must be rejected
    $this->postJson('/store-ppob/inquiry-bill', [
        'buyer_sku_code' => 'bpjs',
        'customer_no' => '0001234567890',
    ])->assertUnauthorized();

    $tenant = Tenant::create([
        'name' => 'Toko Web Pascabayar',
        'slug' => 'toko-web-pascabayar',
        'email' => 'webpasca@example.com',
        'status' => 'active',
        'ppob_balance' => 250000,
        'settings' => [
            'digiflazz' => ['markup_amount' => 2000],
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
        'buyer_sku_code' => 'bpjs',
        'product_name' => 'BPJS Kesehatan',
        'category' => 'Pascabayar',
        'brand' => 'BPJS KESEHATAN',
        'type' => 'Pascabayar',
        'seller_price' => 2500,
        'buyer_price' => 2500,
        'is_active' => true,
    ]);

    // Invalid empty payload must fail validation
    $this->actingAs($user)
        ->postJson('/store-ppob/inquiry-bill', [])
        ->assertUnprocessable();

    Http::fake([
        'https://api.digiflazz.com/v1/transaction' => Http::response([
            'data' => [
                'ref_id' => 'INQ-WEB-BPJS-1',
                'customer_no' => '0001234567890',
                'customer_name' => 'BUDI SANTOSO',
                'buyer_sku_code' => 'bpjs',
                'admin' => 2500,
                'selling_price' => 37500,
                'status' => 'Sukses',
                'message' => 'Transaksi Sukses',
                'desc' => [
                    'lembar_tagihan' => '1',
                    'detail' => [
                        ['periode' => '202612', 'nilai_tagihan' => '35000'],
                    ],
                ],
            ],
        ], 200),
    ]);

    $this->actingAs($user)
        ->postJson('/store-ppob/inquiry-bill', [
            'buyer_sku_code' => 'bpjs',
            'customer_no' => '0001234567890',
        ])
        ->assertOk()
        ->assertJsonPath('customer_name', 'BUDI SANTOSO')
        ->assertJsonStructure([
            'ref_id',
            'customer_no',
            'customer_name',
            'bill_amount',
            'admin_fee',
            'store_cost',
            'selling_price',
            'markup',
        ]);
});
