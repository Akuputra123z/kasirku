<?php

use App\Models\PpobProduct;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;

it('configures per-store digiflazz, checks balance, purchases pulsa, and lists history', function () {
    Http::fake([
        '*/v1/cek-saldo' => Http::response([
            'data' => ['deposit' => 500000],
        ], 200),
        '*/v1/transaction' => Http::response([
            'data' => [
                'status' => 'Sukses',
                'sn' => 'SN1234567890',
                'message' => 'Transaksi Sukses',
            ],
        ], 200),
    ]);

    $tenant = Tenant::factory()->create([
        'name' => 'Konter Mejakas',
        'subscription_status' => 'active',
    ]);
    $owner = User::factory()->storeOwner($tenant)->create();
    Sanctum::actingAs($owner);

    PpobProduct::create([
        'buyer_sku_code' => 'TSEL10',
        'product_name' => 'Telkomsel 10.000',
        'category' => 'Pulsa',
        'brand' => 'TELKOMSEL',
        'type' => 'topup',
        'seller_price' => 10200,
        'buyer_price' => 11700,
        'markup_type' => 'fixed',
        'markup_value' => 1500,
        'unlimited_stock' => true,
        'stock' => 0,
        'multi' => true,
        'is_active' => true,
        'synced_at' => now(),
    ]);

    // 1. Save encrypted per-store Digiflazz credentials
    $this->putJson('/api/v1/ppob/settings', [
        'username' => 'tokoku123',
        'api_key' => 'dev-secret-key-xyz',
        'is_development' => true,
        'markup_amount' => 1800,
    ])->assertOk()
        ->assertJsonPath('configured', true)
        ->assertJsonPath('balance', 500000);

    // 2. List products with store's custom markup (10200 + 1800 = 12000)
    $this->getJson('/api/v1/ppob/products?category=Pulsa')
        ->assertOk()
        ->assertJsonCount(1, 'products')
        ->assertJsonPath('products.0.selling_price', 12000);

    // 3. Purchase pulsa
    $this->postJson('/api/v1/ppob/purchase', [
        'buyer_sku_code' => 'TSEL10',
        'customer_no' => '081234567890',
        'payment_method' => 'Tunai',
    ])->assertCreated()
        ->assertJsonPath('transaction.digiflazz_status', 'Sukses')
        ->assertJsonPath('transaction.digiflazz_sn', 'SN1234567890')
        ->assertJsonPath('transaction.selling_price', 12000)
        ->assertJsonPath('transaction.markup', 1800);

    // 4. List PPOB transactions
    $this->getJson('/api/v1/ppob/transactions')
        ->assertOk()
        ->assertJsonCount(1, 'transactions');
});

it('falls back to paid PLN inquiry when free endpoint fails', function () {
    Http::fake([
        '*/v1/inquiry-pln' => Http::response([
            'data' => ['status' => 'Gagal', 'rc' => '02', 'message' => 'Transaksi Gagal'],
        ], 200),
        '*/v1/transaction' => Http::response([
            'data' => [
                'status' => 'Sukses',
                'sn' => '32121533296/BUDI SANTOSO/R1/1300VA',
                'message' => 'Transaksi Sukses',
            ],
        ], 200),
        '*/v1/cek-saldo' => Http::response([
            'data' => ['deposit' => 200000],
        ], 200),
    ]);

    $tenant = Tenant::factory()->create([
        'name' => 'Konter Mejakas',
        'subscription_status' => 'active',
    ]);
    $owner = User::factory()->storeOwner($tenant)->create();
    Sanctum::actingAs($owner);

    $this->putJson('/api/v1/ppob/settings', [
        'username' => 'tokoku123',
        'api_key' => 'prod-secret-key-xyz',
        'is_development' => false,
        'markup_amount' => 1500,
        'pln_inquiry_sku' => 'cekpln',
    ])->assertOk();

    $this->postJson('/api/v1/ppob/inquiry-pln', [
        'customer_no' => '32121533296',
    ])->assertOk()
        ->assertJsonPath('customer_name', 'BUDI SANTOSO')
        ->assertJsonPath('segment_power', 'R1 / 1300VA');
});
