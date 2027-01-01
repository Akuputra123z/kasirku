<?php

use App\Models\Order;
use App\Models\PpobWalletLedger;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;

uses(RefreshDatabase::class);

function signDigiflazzPayload(array $payload, string $secret): array
{
    $json = json_encode($payload, JSON_UNESCAPED_SLASHES);

    return [
        'json' => $json,
        'signature' => 'sha1='.hash_hmac('sha1', $json, $secret),
    ];
}

function makePpobOrder(array $overrides): Order
{
    return Order::create(array_merge([
        'type' => 'ppob',
        'status' => 'processing',
        'payment_status' => 'paid',
        'payment_method' => 'Tunai',
        'subtotal' => 22000,
        'shipping_cost' => 0,
        'total' => 22000,
        'shipping_address' => 'PPOB',
        'recipient_name' => 'Pelanggan PPOB',
        'recipient_phone' => '081234567890',
        'customer_phone' => '081234567890',
        'ppob_buyer_sku_code' => 'pln20',
        'ppob_seller_price' => 20100,
        'ppob_platform_margin' => 400,
        'ppob_markup' => 1500,
        'digiflazz_status' => 'Pending',
    ], $overrides));
}

it('rejects Digiflazz webhook with invalid or missing HMAC signature', function () {
    config(['digiflazz.webhook_secret' => 'super-secret-webhook-key']);

    $payload = [
        'data' => [
            'ref_id' => 'PPOB-SEC-1',
            'status' => 'Sukses',
            'sn' => 'SN-12345',
        ],
    ];

    // Missing signature -> 403
    $this->postJson('/webhook/digiflazz', $payload)
        ->assertForbidden();

    // Wrong signature -> 403
    $this->postJson('/webhook/digiflazz', $payload, [
        'X-Hub-Signature' => 'sha1=deadbeef',
    ])->assertForbidden();
});

it('updates pending PPOB order to Sukses with SN via signed Digiflazz webhook', function () {
    $secret = 'digiflazz-test-secret';
    config(['digiflazz.webhook_secret' => $secret]);

    $tenant = Tenant::create([
        'name' => 'Toko Webhook Sukses',
        'slug' => 'toko-webhook-sukses',
        'email' => 'whsukses@example.com',
        'status' => 'active',
        'ppob_balance' => 50000,
    ]);
    $user = User::factory()->create();

    $order = makePpobOrder([
        'tenant_id' => $tenant->id,
        'user_id' => $user->id,
        'order_number' => 'PPOB-WH-001',
        'digiflazz_ref_id' => 'DF-WH-SUKSES-1',
    ]);

    $payload = [
        'data' => [
            'ref_id' => 'DF-WH-SUKSES-1',
            'status' => 'Sukses',
            'sn' => '1111-2222-3333-4444-5555/BUDI/R1/1300VA',
            'message' => 'Transaksi Sukses',
        ],
    ];
    $signed = signDigiflazzPayload($payload, $secret);

    $this->call(
        'POST',
        '/webhook/digiflazz',
        [],
        [],
        [],
        [
            'CONTENT_TYPE' => 'application/json',
            'HTTP_X_HUB_SIGNATURE' => $signed['signature'],
            'HTTP_X_DIGIFLAZZ_EVENT' => 'update',
        ],
        $signed['json'],
    )
        ->assertOk()
        ->assertJsonPath('digiflazz_status', 'Sukses')
        ->assertJsonPath('changed', true)
        ->assertJsonPath('refunded', false);

    $order->refresh();
    expect($order->status)->toBe('completed')
        ->and($order->digiflazz_status)->toBe('Sukses')
        ->and($order->digiflazz_sn)->toBe('1111-2222-3333-4444-5555/BUDI/R1/1300VA')
        ->and((float) $tenant->fresh()->ppob_balance)->toBe(50000.0);
});

it('atomically auto-refunds store wallet on Gagal webhook and prevents double refund', function () {
    $secret = 'digiflazz-test-secret';
    config(['digiflazz.webhook_secret' => $secret]);

    $tenant = Tenant::create([
        'name' => 'Toko Webhook Gagal',
        'slug' => 'toko-webhook-gagal',
        'email' => 'whgagal@example.com',
        'status' => 'active',
        'ppob_balance' => 30000,
    ]);
    $user = User::factory()->create();

    $order = makePpobOrder([
        'tenant_id' => $tenant->id,
        'user_id' => $user->id,
        'order_number' => 'PPOB-WH-002',
        'digiflazz_ref_id' => 'DF-WH-GAGAL-1',
    ]);

    $payload = [
        'data' => [
            'ref_id' => 'DF-WH-GAGAL-1',
            'status' => 'Gagal',
            'message' => 'Nomor tujuan salah / gangguan operator',
        ],
    ];
    $signed = signDigiflazzPayload($payload, $secret);

    // First webhook delivery -> refunds Rp 20.500 (20.100 + 400)
    $this->call(
        'POST',
        '/webhook/digiflazz',
        [],
        [],
        [],
        [
            'CONTENT_TYPE' => 'application/json',
            'HTTP_X_HUB_SIGNATURE' => $signed['signature'],
        ],
        $signed['json'],
    )
        ->assertOk()
        ->assertJsonPath('digiflazz_status', 'Gagal')
        ->assertJsonPath('refunded', true);

    expect((float) $tenant->fresh()->ppob_balance)->toBe(50500.0)
        ->and(PpobWalletLedger::where('reference_code', 'refund:DF-WH-GAGAL-1')->count())->toBe(1);

    // Duplicate webhook delivery -> MUST NOT double refund!
    $this->call(
        'POST',
        '/webhook/digiflazz',
        [],
        [],
        [],
        [
            'CONTENT_TYPE' => 'application/json',
            'HTTP_X_HUB_SIGNATURE' => $signed['signature'],
        ],
        $signed['json'],
    )
        ->assertOk()
        ->assertJsonPath('changed', false)
        ->assertJsonPath('refunded', false);

    expect((float) $tenant->fresh()->ppob_balance)->toBe(50500.0)
        ->and(PpobWalletLedger::where('reference_code', 'refund:DF-WH-GAGAL-1')->count())->toBe(1);
});

it('queues B2C Midtrans PPOB order for admin refund without touching store wallet', function () {
    $secret = 'digiflazz-test-secret';
    config(['digiflazz.webhook_secret' => $secret]);

    $tenant = Tenant::create([
        'name' => 'Toko Marketplace B2C',
        'slug' => 'toko-marketplace-b2c',
        'email' => 'b2c@example.com',
        'status' => 'active',
        'ppob_balance' => 100000,
    ]);
    $user = User::factory()->create();

    $order = makePpobOrder([
        'tenant_id' => $tenant->id,
        'user_id' => $user->id,
        'order_number' => 'PPOB-B2C-001',
        'midtrans_order_id' => 'PPOB-B2C-001',
        'payment_method' => 'qris',
        'digiflazz_ref_id' => 'DF-B2C-GAGAL-1',
    ]);

    $payload = [
        'data' => [
            'ref_id' => 'DF-B2C-GAGAL-1',
            'status' => 'Gagal',
            'message' => 'Produk sedang gangguan',
        ],
    ];
    $signed = signDigiflazzPayload($payload, $secret);

    $this->call(
        'POST',
        '/webhook/digiflazz',
        [],
        [],
        [],
        [
            'CONTENT_TYPE' => 'application/json',
            'HTTP_X_HUB_SIGNATURE' => $signed['signature'],
        ],
        $signed['json'],
    )
        ->assertOk()
        ->assertJsonPath('refunded', true);

    $order->refresh();
    expect($order->status)->toBe('cancelled')
        ->and($order->payment_status)->toBe('refund_pending')
        ->and((float) $tenant->fresh()->ppob_balance)->toBe(100000.0);
});

it('reconciles aged pending PPOB orders via Artisan command and skips fresh orders', function () {
    config([
        'digiflazz.username' => 'central-user',
        'digiflazz.secret_key' => 'prod-key',
        'digiflazz.is_development' => false,
    ]);

    $tenant = Tenant::create([
        'name' => 'Toko Reconcile',
        'slug' => 'toko-reconcile',
        'email' => 'reconcile@example.com',
        'status' => 'active',
        'ppob_balance' => 10000,
    ]);
    $user = User::factory()->create();

    // Aged pending order #1 -> will become Sukses
    $agedSuccess = makePpobOrder([
        'tenant_id' => $tenant->id,
        'user_id' => $user->id,
        'order_number' => 'PPOB-REC-001',
        'ppob_seller_price' => 10100,
        'ppob_platform_margin' => 400,
        'digiflazz_ref_id' => 'DF-REC-OK',
    ]);
    Order::where('id', $agedSuccess->id)->update(['created_at' => now()->subMinutes(10)]);

    // Aged pending order #2 -> will become Gagal & auto-refund Rp 10.500
    $agedFail = makePpobOrder([
        'tenant_id' => $tenant->id,
        'user_id' => $user->id,
        'order_number' => 'PPOB-REC-002',
        'ppob_seller_price' => 10100,
        'ppob_platform_margin' => 400,
        'digiflazz_ref_id' => 'DF-REC-FAIL',
    ]);
    Order::where('id', $agedFail->id)->update(['created_at' => now()->subMinutes(8)]);

    // Fresh pending order (< 2 min) -> must be skipped by min-age=2
    $fresh = makePpobOrder([
        'tenant_id' => $tenant->id,
        'user_id' => $user->id,
        'order_number' => 'PPOB-REC-003',
        'ppob_seller_price' => 10100,
        'ppob_platform_margin' => 400,
        'digiflazz_ref_id' => 'DF-REC-FRESH',
    ]);

    Http::fake([
        'https://api.digiflazz.com/v1/check-status' => Http::sequence()
            ->push([
                'data' => [
                    'ref_id' => 'DF-REC-OK',
                    'status' => 'Sukses',
                    'sn' => 'SN-RECONCILED-999',
                    'message' => 'Transaksi Sukses',
                ],
            ], 200)
            ->push([
                'data' => [
                    'ref_id' => 'DF-REC-FAIL',
                    'status' => 'Gagal',
                    'message' => 'Timeout operator',
                ],
            ], 200),
    ]);

    $this->artisan('ppob:reconcile-pending', ['--min-age' => 2])
        ->expectsOutputToContain('checked=2, completed=1, failed_refunded=1, still_pending=0, errors=0')
        ->assertSuccessful();

    expect($agedSuccess->fresh()->status)->toBe('completed')
        ->and($agedSuccess->fresh()->digiflazz_sn)->toBe('SN-RECONCILED-999')
        ->and($agedFail->fresh()->status)->toBe('cancelled')
        ->and($fresh->fresh()->digiflazz_status)->toBe('Pending')
        ->and((float) $tenant->fresh()->ppob_balance)->toBe(20500.0);
});
