<?php

use App\Models\Category;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use App\Services\QrisDynamicService;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\PermissionRegistrar;

beforeEach(function () {
    app(PermissionRegistrar::class)->forgetCachedPermissions();

    $this->tenant = Tenant::factory()->create([
        'subscription_status' => 'active',
        'subscription_tier' => 'premium',
    ]);

    foreach (['manage-pos', 'manage-shifts', 'view-history'] as $permission) {
        Permission::firstOrCreate(['name' => $permission, 'guard_name' => 'web']);
    }

    $this->user = User::factory()->storeOwner($this->tenant)->create([
        'email' => 'kasir-mobile@test.com',
        'password' => bcrypt('secret123'),
    ]);
    $this->user->givePermissionTo(['manage-pos', 'manage-shifts', 'view-history']);

    $this->category = Category::factory()->create([
        'tenant_id' => $this->tenant->id,
        'name' => 'Minuman',
    ]);

    $this->product = Product::factory()->create([
        'tenant_id' => $this->tenant->id,
        'category_id' => $this->category->id,
        'name' => 'Es Kopi Susu',
        'sku' => 'KOPI-001',
        'barcode' => '8991234567890',
        'price' => 25000,
        'stock' => 20,
        'status' => 'active',
    ]);

    $this->cashMethod = PaymentMethod::factory()->create([
        'tenant_id' => $this->tenant->id,
        'name' => 'Tunai',
        'type' => 'cash',
        'is_active' => true,
    ]);

    $this->qrisMethod = PaymentMethod::factory()->create([
        'tenant_id' => $this->tenant->id,
        'name' => 'QRIS Toko',
        'type' => 'qris',
        'is_active' => true,
    ]);
});

function buildTestStaticQris(): string
{
    $service = app(QrisDynamicService::class);
    $merchantAccountValue = '0014ID.CO.QRIS.WWW01189360091430000012340215ID10200123456780303UMI';
    $merchantAccountTag = '26'.str_pad((string) strlen($merchantAccountValue), 2, '0', STR_PAD_LEFT).$merchantAccountValue;

    $body = '000201010211'
        .$merchantAccountTag
        .'5204581253033605802ID'
        .'5912KASIRKU CAFE'
        .'6007BANDUNG'
        .'6105401116304';

    return $body.$service->crc16($body);
}

test('alur lengkap mobile POS API: login, shift, bootstrap, QRIS, transaksi, riwayat, dashboard, logout', function () {
    // 1. Login
    $loginRes = $this->postJson('/api/v1/auth/login', [
        'email' => 'kasir-mobile@test.com',
        'password' => 'secret123',
        'device_name' => 'Pixel 8',
    ])->assertOk();

    $token = $loginRes->json('token');
    expect($token)->not->toBeEmpty();
    expect($loginRes->json('store.id'))->toBe($this->tenant->id);

    $headers = ['Authorization' => "Bearer {$token}"];

    // 2. Cek /me
    $this->withHeaders($headers)
        ->getJson('/api/v1/auth/me')
        ->assertOk()
        ->assertJsonPath('user.email', 'kasir-mobile@test.com')
        ->assertJsonPath('active_shift', null);

    // 3. Checkout ditolak sebelum buka shift
    $this->withHeaders($headers)
        ->postJson('/api/v1/pos/transactions', [
            'items' => [['product_id' => $this->product->id, 'quantity' => 1]],
            'paid_amount' => 25000,
            'payment_method_id' => $this->cashMethod->id,
        ])
        ->assertStatus(422);

    // 4. Buka shift
    $shiftRes = $this->withHeaders($headers)
        ->postJson('/api/v1/shifts/start', [
            'starting_cash' => 100000,
        ])
        ->assertCreated();

    $shiftId = $shiftRes->json('shift.id');
    expect($shiftId)->not->toBeNull();

    // 5. Bootstrap POS & scan barcode
    $this->withHeaders($headers)
        ->getJson('/api/v1/pos/bootstrap')
        ->assertOk()
        ->assertJsonCount(1, 'products')
        ->assertJsonPath('active_shift.id', $shiftId);

    $this->withHeaders($headers)
        ->getJson('/api/v1/pos/scan/8991234567890')
        ->assertOk()
        ->assertJsonPath('found', true);

    // 6. Simpan QRIS statis dari mobile & generate QRIS dinamis
    $staticQris = buildTestStaticQris();
    $this->withHeaders($headers)
        ->postJson('/api/v1/store/qris', [
            'qris_static_payload' => $staticQris,
        ])
        ->assertOk()
        ->assertJsonPath('qris_configured', true)
        ->assertJsonPath('qris_merchant_name', 'KASIRKU CAFE');

    $qrisRes = $this->withHeaders($headers)
        ->getJson('/api/v1/pos/qris-dynamic?amount=50000')
        ->assertOk()
        ->assertJsonPath('configured', true)
        ->assertJsonPath('amount', 50000);

    expect($qrisRes->json('payload'))->toContain('540550000');

    // 7. Buat transaksi POS (2x Es Kopi Susu = 50.000, bayar Tunai 100.000 -> kembalian 50.000)
    $trxRes = $this->withHeaders($headers)
        ->postJson('/api/v1/pos/transactions', [
            'items' => [
                ['product_id' => $this->product->id, 'quantity' => 2],
            ],
            'paid_amount' => 100000,
            'payment_method_id' => $this->cashMethod->id,
        ])
        ->assertCreated()
        ->assertJsonPath('transaction.total_amount', 50000)
        ->assertJsonPath('transaction.change_amount', 50000);

    $this->product->refresh();
    expect($this->product->stock)->toBe(18);

    // 8. Riwayat transaksi & Dashboard
    $this->withHeaders($headers)
        ->getJson('/api/v1/transactions')
        ->assertOk()
        ->assertJsonPath('summary.today_revenue', 50000)
        ->assertJsonPath('summary.today_transactions', 1);

    $this->withHeaders($headers)
        ->getJson('/api/v1/dashboard')
        ->assertOk()
        ->assertJsonPath('today_revenue', 50000)
        ->assertJsonPath('today_transactions', 1);

    $this->withHeaders($headers)
        ->getJson('/api/v1/reports?period=today')
        ->assertOk()
        ->assertJsonPath('summary.total_revenue', 50000)
        ->assertJsonPath('summary.total_transactions', 1)
        ->assertJsonPath('top_products.0.name', 'Es Kopi Susu')
        ->assertJsonPath('top_products.0.total_qty', 2);

    // 9. Tutup shift (expected cash = 100.000 modal + 50.000 tunai = 150.000)
    $this->withHeaders($headers)
        ->postJson("/api/v1/shifts/{$shiftId}/close", [
            'actual_cash' => 150000,
            'notes' => 'Pas',
        ])
        ->assertOk()
        ->assertJsonPath('shift.expected_cash', 150000)
        ->assertJsonPath('shift.is_open', false);

    // 10. Logout
    $this->withHeaders($headers)
        ->postJson('/api/v1/auth/logout')
        ->assertOk();
});

test('daftar toko baru lewat /api/v1/auth/register wajib verifikasi OTP lalu membuat token POS aktif', function () {
    \Illuminate\Support\Facades\Notification::fake();

    $res = $this->postJson('/api/v1/auth/register', [
        'store_name' => 'Warung Kopi Baru',
        'email' => 'owner-baru@kasirku.test',
        'password' => 'password123',
        'device_name' => 'Pixel 8',
    ])->assertCreated();

    expect($res->json('requires_verification'))->toBeTrue();
    expect($res->json('token'))->toBeNull();

    $newUser = User::where('email', 'owner-baru@kasirku.test')->firstOrFail();

    $verify = $this->postJson('/api/v1/auth/verify-otp', [
        'email' => 'owner-baru@kasirku.test',
        'code' => $newUser->email_verification_code,
        'device_name' => 'Pixel 8',
    ])->assertOk();

    $token = $verify->json('token');
    expect($token)->not->toBeEmpty();
    expect($verify->json('store.name'))->toBe('Warung Kopi Baru');
    expect($verify->json('user.store_role'))->toBe('owner');

    $this->withHeaders(['Authorization' => "Bearer {$token}"])
        ->getJson('/api/v1/pos/bootstrap')
        ->assertOk()
        ->assertJsonCount(4, 'payment_methods');
});
