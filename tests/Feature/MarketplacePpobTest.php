<?php

use App\Jobs\ProcessPpobOrderAfterPayment;
use App\Models\Order;
use App\Models\PpobProduct;
use App\Models\Tenant;
use App\Models\User;
use App\Services\DigiflazzService;
use App\Services\MidtransService;
use App\Services\PpobWalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;

uses(RefreshDatabase::class);

it('calculates anti-rugi B2C buyer pricing covering Midtrans QRIS MDR on all nominals', function () {
    config([
        'digiflazz.buyer_service_fee' => 1500,
        'digiflazz.buyer_qris_mdr_percent' => 0.7,
    ]);

    $wallet = app(PpobWalletService::class);

    // Token PLN 20k (modal 20.100)
    $small = $wallet->calculateBuyerPricing(20100);
    expect($small['buyer_price'])->toBe(21800)
        ->and($small['platform_net_margin'])->toBeGreaterThanOrEqual(1500);

    // Token PLN 100k (modal 100.100)
    $medium = $wallet->calculateBuyerPricing(100100);
    expect($medium['buyer_price'])->toBe(102400)
        ->and($medium['platform_net_margin'])->toBeGreaterThanOrEqual(1500);

    // Token PLN 500k (modal 500.100)
    $large = $wallet->calculateBuyerPricing(500100);
    expect($large['buyer_price'])->toBe(505200)
        ->and($large['platform_net_margin'])->toBeGreaterThanOrEqual(1500);
});

it('blocks internal apicek SKU, enforces anti-spam limit, and records platform margin on buyer PPOB order', function () {
    config([
        'digiflazz.pln_inquiry_sku' => 'apicek',
        'digiflazz.buyer_service_fee' => 1500,
        'digiflazz.buyer_qris_mdr_percent' => 0.7,
    ]);

    $tenant = Tenant::create([
        'name' => 'Mejakas Official',
        'slug' => 'mejakas-official',
        'email' => 'official@mejakas.com',
        'status' => 'active',
    ]);

    $buyer = User::factory()->create(['email_verified_at' => now()]);

    PpobProduct::create([
        'buyer_sku_code' => 'apicek',
        'product_name' => 'Cek PLN Internal',
        'category' => 'PLN',
        'brand' => 'PLN',
        'type' => 'Umum',
        'seller_price' => 5,
        'buyer_price' => 10,
        'is_active' => true,
    ]);

    PpobProduct::create([
        'buyer_sku_code' => 'pln100',
        'product_name' => 'PLN 100.000',
        'category' => 'PLN',
        'brand' => 'PLN',
        'type' => 'Umum',
        'seller_price' => 100100,
        'buyer_price' => 101100,
        'is_active' => true,
    ]);

    // 1. Internal apicek SKU cannot be ordered by buyers
    $this->actingAs($buyer)
        ->post('/ppob/order', [
            'buyer_sku_code' => 'apicek',
            'customer_no' => '32121533296',
        ])
        ->assertSessionHas('error');

    expect(Order::count())->toBe(0);

    // 2. Valid buyer order uses anti-rugi pricing (102.400) & records platform_margin >= 1500
    $mockMidtrans = Mockery::mock(MidtransService::class);
    $mockMidtrans->shouldReceive('chargeQris')->once()->andReturn([
        'status_code' => '201',
        'transaction_id' => 'mid-b2c-1',
        'transaction_status' => 'pending',
        'payment_type' => 'qris',
        'gross_amount' => '102400.00',
        'actions' => [
            ['name' => 'generate-qr-code', 'url' => 'https://api.midtrans.com/qr/test'],
        ],
    ]);
    $this->app->instance(MidtransService::class, $mockMidtrans);

    $this->actingAs($buyer)
        ->post('/ppob/order', [
            'buyer_sku_code' => 'pln100',
            'customer_no' => '32121533296',
            'customer_name' => 'DARWATI.D',
        ])
        ->assertRedirect();

    $order = Order::first();
    expect($order)->not->toBeNull()
        ->and((float) $order->total)->toBe(102400.0)
        ->and((float) $order->ppob_platform_margin)->toBeGreaterThanOrEqual(1500.0);

    // 3. Anti-spam: 3 unpaid orders in 30 minutes blocks a 4th
    for ($i = 0; $i < 2; $i++) {
        Order::create([
            'type' => 'ppob',
            'order_number' => 'PPOB-SPAM-'.$i,
            'user_id' => $buyer->id,
            'tenant_id' => $tenant->id,
            'status' => 'pending',
            'subtotal' => 21800,
            'shipping_cost' => 0,
            'total' => 21800,
            'payment_status' => 'unpaid',
            'shipping_address' => 'PPOB',
            'recipient_name' => $buyer->name,
            'recipient_phone' => '081234567890',
        ]);
    }

    $this->actingAs($buyer)
        ->post('/ppob/order', [
            'buyer_sku_code' => 'pln100',
            'customer_no' => '32121533296',
        ])
        ->assertSessionHas('error');

    expect(Order::count())->toBe(3);
});

it('marks paid B2C PPOB order as refund_pending when Digiflazz fails', function () {
    config([
        'digiflazz.username' => 'central-user',
        'digiflazz.production_key' => 'prod-key',
        'digiflazz.development' => false,
    ]);

    $tenant = Tenant::create([
        'name' => 'Mejakas Official',
        'slug' => 'mejakas-official-2',
        'email' => 'official2@mejakas.com',
        'status' => 'active',
    ]);
    $buyer = User::factory()->create();

    $order = Order::create([
        'type' => 'ppob',
        'order_number' => 'PPOB-FAIL-001',
        'user_id' => $buyer->id,
        'tenant_id' => $tenant->id,
        'status' => 'confirmed',
        'subtotal' => 21800,
        'shipping_cost' => 0,
        'total' => 21800,
        'payment_status' => 'paid',
        'shipping_address' => 'PPOB',
        'recipient_name' => $buyer->name,
        'recipient_phone' => '081234567890',
        'customer_phone' => '32121533296',
        'ppob_buyer_sku_code' => 'pln20',
    ]);

    Http::fake([
        'https://api.digiflazz.com/v1/transaction' => Http::response([
            'data' => [
                'ref_id' => 'PPOB-FAIL-001',
                'status' => 'Gagal',
                'rc' => '50',
                'message' => 'Transaksi Gagal di Provider',
            ],
        ], 200),
    ]);

    (new ProcessPpobOrderAfterPayment($order))->handle(app(DigiflazzService::class));

    $order->refresh();
    expect($order->digiflazz_status)->toBe('failed')
        ->and($order->status)->toBe('cancelled')
        ->and($order->payment_status)->toBe('refund_pending');
});
