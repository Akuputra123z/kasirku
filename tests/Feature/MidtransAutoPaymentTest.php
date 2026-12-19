<?php

use App\Jobs\ProcessPpobOrderAfterPayment;
use App\Models\Category;
use App\Models\Order;
use App\Models\Product;
use App\Models\Subscription;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;

beforeEach(function () {
    config()->set('midtrans.server_key', 'test-server-key');
    config()->set('midtrans.merchant_id', 'G123456');
    config()->set('midtrans.is_production', false);

    $this->tenant = Tenant::factory()->create();
    $this->user = User::factory()->create();
    $this->category = Category::factory()->create(['tenant_id' => $this->tenant->id]);
    $this->product = Product::factory()->create([
        'tenant_id' => $this->tenant->id,
        'category_id' => $this->category->id,
        'price' => 50000,
        'stock' => 10,
    ]);
});

function midtransSignature(string $orderId, string $statusCode, string $grossAmount): string
{
    return hash('sha512', $orderId.$statusCode.$grossAmount.'test-server-key');
}

test('webhook pending lalu settlement dengan transaction_id sama otomatis mengubah order ke paid', function () {
    Queue::fake();

    $order = Order::create([
        'type' => 'marketplace',
        'order_number' => 'ORD-AUTO-001',
        'user_id' => $this->user->id,
        'tenant_id' => $this->tenant->id,
        'status' => 'pending',
        'subtotal' => 50000,
        'shipping_cost' => 0,
        'total' => 50000,
        'payment_status' => 'unpaid',
        'shipping_address' => 'Jl. Merdeka 1',
        'recipient_name' => 'Budi',
        'recipient_phone' => '08123456789',
        'midtrans_order_id' => 'ORD-AUTO-001',
        'midtrans_transaction_id' => 'TXN-SAME-001',
    ]);

    Http::fakeSequence()
        ->push([
            'order_id' => 'ORD-AUTO-001',
            'transaction_id' => 'TXN-SAME-001',
            'transaction_status' => 'pending',
            'payment_type' => 'qris',
            'gross_amount' => '50000.00',
            'status_code' => '201',
        ], 200)
        ->push([
            'order_id' => 'ORD-AUTO-001',
            'transaction_id' => 'TXN-SAME-001',
            'transaction_status' => 'settlement',
            'payment_type' => 'qris',
            'gross_amount' => '50000.00',
            'status_code' => '200',
        ], 200);

    // 1. Webhook pertama: pending
    $this->postJson(route('webhook.midtrans'), [
        'order_id' => 'ORD-AUTO-001',
        'status_code' => '201',
        'gross_amount' => '50000.00',
        'merchant_id' => 'G123456',
        'signature_key' => midtransSignature('ORD-AUTO-001', '201', '50000.00'),
    ])->assertOk();

    $order->refresh();
    expect($order->payment_status)->toBe('pending');
    expect($order->payments()->count())->toBe(1);
    expect($order->payments()->first()->status)->toBe('pending');

    // 2. Webhook kedua: settlement dengan transaction_id SAMA (sebelumnya bug men-drop webhook ini!)
    $this->postJson(route('webhook.midtrans'), [
        'order_id' => 'ORD-AUTO-001',
        'status_code' => '200',
        'gross_amount' => '50000.00',
        'merchant_id' => 'G123456',
        'signature_key' => midtransSignature('ORD-AUTO-001', '200', '50000.00'),
    ])->assertOk();

    $order->refresh();
    expect($order->payment_status)->toBe('paid');
    expect($order->status)->toBe('confirmed');
    expect($order->payment_method)->toBe('qris');
    expect($order->payments()->count())->toBe(1);
    expect($order->payments()->first()->status)->toBe('settlement');
});

test('polling OrderController::show pada order PPOB berstatus pending otomatis melunasi dan dispatch Digiflazz', function () {
    Queue::fake();

    $order = Order::create([
        'type' => 'ppob',
        'order_number' => 'PPOB-AUTO-002',
        'user_id' => $this->user->id,
        'tenant_id' => $this->tenant->id,
        'status' => 'pending',
        'subtotal' => 25000,
        'shipping_cost' => 0,
        'total' => 25000,
        'payment_status' => 'pending',
        'shipping_address' => '-',
        'recipient_name' => 'Budi',
        'recipient_phone' => '081234567890',
        'customer_phone' => '081234567890',
        'ppob_category' => 'Pulsa',
        'ppob_buyer_sku_code' => 'xld25',
        'midtrans_order_id' => 'PPOB-AUTO-002-VA-101010',
        'midtrans_transaction_id' => 'TXN-PPOB-002',
    ]);

    Http::fake([
        'api.sandbox.midtrans.com/v2/PPOB-AUTO-002-VA-101010/status' => Http::response([
            'order_id' => 'PPOB-AUTO-002-VA-101010',
            'transaction_id' => 'TXN-PPOB-002',
            'transaction_status' => 'settlement',
            'payment_type' => 'bank_transfer',
            'va_numbers' => [['bank' => 'bca', 'va_number' => '1234567890']],
            'gross_amount' => '25000.00',
            'status_code' => '200',
        ], 200),
    ]);

    $this->actingAs($this->user)
        ->get(route('marketplace.orders.show', $order))
        ->assertOk();

    $order->refresh();
    expect($order->payment_status)->toBe('paid');
    expect($order->status)->toBe('confirmed');
    expect($order->payment_method)->toBe('bank_transfer');
    expect($order->payments()->first()->bank)->toBe('bca');
    expect($order->payments()->first()->va_number)->toBe('1234567890');

    Queue::assertPushed(ProcessPpobOrderAfterPayment::class, fn ($job) => $job->order->id === $order->id);
});

test('webhook expire mengembalikan stok produk dan menandai order gagal', function () {
    $order = Order::create([
        'type' => 'marketplace',
        'order_number' => 'ORD-EXP-003',
        'user_id' => $this->user->id,
        'tenant_id' => $this->tenant->id,
        'status' => 'pending',
        'subtotal' => 50000,
        'shipping_cost' => 0,
        'total' => 50000,
        'payment_status' => 'pending',
        'shipping_address' => 'Jl. Merdeka 1',
        'recipient_name' => 'Budi',
        'recipient_phone' => '08123456789',
        'midtrans_order_id' => 'ORD-EXP-003',
        'midtrans_transaction_id' => 'TXN-EXP-003',
    ]);

    $order->items()->create([
        'product_id' => $this->product->id,
        'product_name' => $this->product->name,
        'quantity' => 2,
        'price' => 25000,
        'subtotal' => 50000,
    ]);

    Http::fake([
        'api.sandbox.midtrans.com/v2/ORD-EXP-003/status' => Http::response([
            'order_id' => 'ORD-EXP-003',
            'transaction_id' => 'TXN-EXP-003',
            'transaction_status' => 'expire',
            'payment_type' => 'qris',
            'gross_amount' => '50000.00',
            'status_code' => '202',
        ], 200),
    ]);

    $this->postJson(route('webhook.midtrans'), [
        'order_id' => 'ORD-EXP-003',
        'status_code' => '202',
        'gross_amount' => '50000.00',
        'merchant_id' => 'G123456',
        'signature_key' => midtransSignature('ORD-EXP-003', '202', '50000.00'),
    ])->assertOk();

    $order->refresh();
    $this->product->refresh();

    expect($order->payment_status)->toBe('failed');
    expect($order->status)->toBe('cancelled');
    expect($this->product->stock)->toBe(12);
});

test('webhook subscription settlement mengaktifkan premium dan expire menandai expired', function () {
    $subPaid = Subscription::create([
        'tenant_id' => $this->tenant->id,
        'package' => 'monthly',
        'amount' => 100000,
        'midtrans_order_id' => 'SUB-AUTO-PAID',
        'payment_method' => 'qris',
        'status' => 'pending',
    ]);

    $subExpired = Subscription::create([
        'tenant_id' => $this->tenant->id,
        'package' => 'yearly',
        'amount' => 1000000,
        'midtrans_order_id' => 'SUB-AUTO-EXP',
        'payment_method' => 'bca_va',
        'status' => 'pending',
    ]);

    Http::fake([
        'api.sandbox.midtrans.com/v2/SUB-AUTO-PAID/status' => Http::response([
            'order_id' => 'SUB-AUTO-PAID',
            'transaction_id' => 'TXN-SUB-1',
            'transaction_status' => 'settlement',
            'payment_type' => 'qris',
            'gross_amount' => '100000.00',
            'status_code' => '200',
        ], 200),
        'api.sandbox.midtrans.com/v2/SUB-AUTO-EXP/status' => Http::response([
            'order_id' => 'SUB-AUTO-EXP',
            'transaction_id' => 'TXN-SUB-2',
            'transaction_status' => 'expire',
            'payment_type' => 'bank_transfer',
            'gross_amount' => '1000000.00',
            'status_code' => '202',
        ], 200),
    ]);

    $this->postJson(route('webhook.midtrans'), [
        'order_id' => 'SUB-AUTO-PAID',
        'status_code' => '200',
        'gross_amount' => '100000.00',
        'merchant_id' => 'G123456',
        'signature_key' => midtransSignature('SUB-AUTO-PAID', '200', '100000.00'),
    ])->assertOk();

    $this->postJson(route('webhook.midtrans'), [
        'order_id' => 'SUB-AUTO-EXP',
        'status_code' => '202',
        'gross_amount' => '1000000.00',
        'merchant_id' => 'G123456',
        'signature_key' => midtransSignature('SUB-AUTO-EXP', '202', '1000000.00'),
    ])->assertOk();

    $subPaid->refresh();
    $subExpired->refresh();
    $this->tenant->refresh();

    expect($subPaid->status)->toBe('paid');
    expect($this->tenant->subscription_tier)->toBe('premium');
    expect($subExpired->status)->toBe('expired');
});

test('command payments:sync-midtrans menyinkronkan otomatis order dan langganan pending', function () {
    Queue::fake();

    $order = Order::create([
        'type' => 'marketplace',
        'order_number' => 'ORD-SYNC-004',
        'user_id' => $this->user->id,
        'tenant_id' => $this->tenant->id,
        'status' => 'pending',
        'subtotal' => 75000,
        'shipping_cost' => 0,
        'total' => 75000,
        'payment_status' => 'pending',
        'shipping_address' => 'Jl. Merdeka 1',
        'recipient_name' => 'Ani',
        'recipient_phone' => '08123456789',
        'midtrans_order_id' => 'ORD-SYNC-004',
        'midtrans_transaction_id' => 'TXN-SYNC-004',
    ]);

    $sub = Subscription::create([
        'tenant_id' => $this->tenant->id,
        'package' => 'monthly',
        'amount' => 100000,
        'midtrans_order_id' => 'SUB-SYNC-004',
        'payment_method' => 'qris',
        'status' => 'pending',
    ]);

    Http::fake([
        'api.sandbox.midtrans.com/v2/ORD-SYNC-004/status' => Http::response([
            'order_id' => 'ORD-SYNC-004',
            'transaction_id' => 'TXN-SYNC-004',
            'transaction_status' => 'settlement',
            'payment_type' => 'qris',
            'gross_amount' => '75000.00',
            'status_code' => '200',
        ], 200),
        'api.sandbox.midtrans.com/v2/SUB-SYNC-004/status' => Http::response([
            'order_id' => 'SUB-SYNC-004',
            'transaction_id' => 'TXN-SUB-SYNC-4',
            'transaction_status' => 'settlement',
            'payment_type' => 'qris',
            'gross_amount' => '100000.00',
            'status_code' => '200',
        ], 200),
    ]);

    $this->artisan('payments:sync-midtrans')
        ->assertSuccessful();

    $order->refresh();
    $sub->refresh();

    expect($order->payment_status)->toBe('paid');
    expect($order->status)->toBe('confirmed');
    expect($sub->status)->toBe('paid');
});
