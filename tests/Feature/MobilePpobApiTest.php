<?php

use App\Models\Order;
use App\Models\PpobProduct;
use App\Models\PpobWalletLedger;
use App\Models\Tenant;
use App\Models\User;
use App\Services\PpobWalletService;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;

it('enforces store wallet balance, platform margin, idempotency, and auto-refund on failure', function () {
    Cache::flush();

    $tenant = Tenant::factory()->create([
        'name' => 'Konter Mejakas',
        'subscription_status' => 'active',
        'ppob_balance' => 0,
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

    // 1. Reject purchase when store wallet balance is 0
    $this->postJson('/api/v1/ppob/purchase', [
        'buyer_sku_code' => 'TSEL10',
        'customer_no' => '081234567890',
    ])->assertStatus(422);

    expect((float) $tenant->fresh()->ppob_balance)->toBe(0.0);

    // 2. Credit wallet via idempotent top-up settlement (simulate duplicate webhook)
    $ledger = PpobWalletLedger::create([
        'tenant_id' => $tenant->id,
        'user_id' => $owner->id,
        'type' => 'topup',
        'amount' => 50000,
        'balance_before' => 0,
        'balance_after' => 0,
        'reference_code' => 'topup:TOPUP-TEST-001',
        'status' => 'pending',
        'payment_method' => 'QRIS',
        'midtrans_order_id' => 'TOPUP-TEST-001',
    ]);

    $wallet = app(PpobWalletService::class);
    $wallet->handleTopUpSuccess('TOPUP-TEST-001', 'MT-TX-1');
    $wallet->handleTopUpSuccess('TOPUP-TEST-001', 'MT-TX-1'); // duplicate webhook must be ignored

    expect((float) $tenant->fresh()->ppob_balance)->toBe(50000.0);

    // 3. Check product catalog includes platform margin + default Rp 500 upward rounding
    // (10200 + 400 = 10600 modal toko, +1500 = 12100 -> dibulatkan ke atas Rp 500 = 12500)
    $this->getJson('/api/v1/ppob/products?category=Pulsa')
        ->assertOk()
        ->assertJsonPath('products.0.seller_price', 10600)
        ->assertJsonPath('products.0.selling_price', 12500);

    // 4. Successful purchase deducts storeCost (10600) & records platform margin (400)
    Http::fake([
        '*/v1/transaction' => Http::response([
            'data' => [
                'status' => 'Sukses',
                'sn' => 'SN987654321',
                'message' => 'Transaksi Sukses',
            ],
        ], 200),
    ]);

    $this->postJson('/api/v1/ppob/purchase', [
        'buyer_sku_code' => 'TSEL10',
        'customer_no' => '081234567890',
        'idempotency_key' => 'IDEMP-001',
    ])->assertCreated()
        ->assertJsonPath('transaction.digiflazz_status', 'Sukses')
        ->assertJsonPath('transaction.digiflazz_sn', 'SN987654321')
        ->assertJsonPath('wallet_balance', 39400);

    // Duplicate double-tap with same idempotency_key must NOT debit again
    $this->postJson('/api/v1/ppob/purchase', [
        'buyer_sku_code' => 'TSEL10',
        'customer_no' => '081234567890',
        'idempotency_key' => 'IDEMP-001',
    ])->assertOk()
        ->assertJsonPath('wallet_balance', 39400);

    $order = Order::where('tenant_id', $tenant->id)->where('type', 'ppob')->first();
    expect((float) $order->ppob_seller_price)->toBe(10200.0);
    expect((float) $order->ppob_platform_margin)->toBe(400.0);
    expect((float) $order->ppob_markup)->toBe(1900.0); // 1500 margin + 400 selisih pembulatan Rp 500

    // 5. Wallet ledgers endpoint lists topup & debit
    $this->getJson('/api/v1/ppob/wallet/ledgers')
        ->assertOk()
        ->assertJsonPath('wallet_balance', 39400)
        ->assertJsonCount(2, 'ledgers');
});

it('auto-refunds store wallet when Digiflazz transaction fails', function () {
    Cache::flush();
    Http::fake([
        '*/v1/transaction' => Http::response([
            'data' => [
                'status' => 'Gagal',
                'rc' => '02',
                'message' => 'Nomor tujuan salah',
            ],
        ], 200),
    ]);

    $tenant = Tenant::factory()->create([
        'name' => 'Konter Refund Test',
        'subscription_status' => 'active',
        'ppob_balance' => 30000,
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

    $this->postJson('/api/v1/ppob/purchase', [
        'buyer_sku_code' => 'TSEL10',
        'customer_no' => '081200000000',
    ])->assertStatus(422)
        ->assertJsonPath('wallet_balance', 30000);

    expect((float) $tenant->fresh()->ppob_balance)->toBe(30000.0);
    expect(PpobWalletLedger::where('tenant_id', $tenant->id)->where('type', 'refund')->count())->toBe(1);
});

it('falls back to paid PLN inquiry SKU when free inquiry fails', function () {
    config()->set('digiflazz.pln_inquiry_sku', 'apicek');
    Http::fake([
        '*/v1/inquiry-pln' => Http::response([
            'data' => ['status' => 'Gagal', 'rc' => '02', 'message' => 'Transaksi Gagal'],
        ], 200),
        '*/v1/transaction' => Http::response([
            'data' => [
                'status' => 'Sukses',
                'sn' => '32121533296/DARWATI.D/R1/1300VA',
                'message' => 'Transaksi Sukses',
            ],
        ], 200),
    ]);

    $tenant = Tenant::factory()->create([
        'name' => 'Konter PLN',
        'subscription_status' => 'active',
    ]);
    $owner = User::factory()->storeOwner($tenant)->create();
    Sanctum::actingAs($owner);

    $this->postJson('/api/v1/ppob/inquiry-pln', [
        'customer_no' => '32121533296',
    ])->assertOk()
        ->assertJsonPath('customer_name', 'DARWATI.D')
        ->assertJsonPath('segment_power', 'R1 / 1300VA');
});
