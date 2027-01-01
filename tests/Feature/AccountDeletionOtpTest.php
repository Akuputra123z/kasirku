<?php

use App\Models\Product;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use App\Notifications\AccountDeletionOtpNotification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\RateLimiter;
use Laravel\Sanctum\Sanctum;

uses(RefreshDatabase::class);

function makeTenantAuthenticatedUser(): array
{
    $tenant = Tenant::create([
        'name' => 'Toko Uji Hapus',
        'slug' => 'toko-uji-hapus-'.uniqid(),
        'status' => 'active',
    ]);

    $user = User::factory()->create([
        'email' => 'hapus-'.uniqid().'@mejakas.test',
    ]);

    TenantUser::create([
        'tenant_id' => $tenant->id,
        'user_id' => $user->id,
        'role' => 'owner',
        'is_active' => true,
    ]);

    Sanctum::actingAs($user);

    return [$tenant, $user];
}

test('delete account requires valid 6-digit OTP and enforces resend cooldown', function () {
    Notification::fake();

    [$tenant, $user] = makeTenantAuthenticatedUser();
    RateLimiter::clear('account-delete-otp-send:'.$user->id);
    RateLimiter::clear('account-delete-otp-verify:'.$user->id);

    // 1. Delete without OTP must fail validation (422)
    $this->postJson('/api/v1/account/delete', [
        'confirmation' => 'HAPUS',
    ])->assertStatus(422)
        ->assertJsonValidationErrors(['otp_code']);

    // 2. Send OTP succeeds & dispatches AccountDeletionOtpNotification
    $this->postJson('/api/v1/account/delete/send-otp')
        ->assertOk()
        ->assertJsonStructure(['message', 'email', 'cooldown_seconds']);

    $sentCode = null;
    Notification::assertSentTo(
        $user,
        AccountDeletionOtpNotification::class,
        function (AccountDeletionOtpNotification $notification) use (&$sentCode) {
            $sentCode = $notification->code;

            return strlen($sentCode) === 6 && ctype_digit($sentCode);
        },
    );

    expect($sentCode)->not->toBeNull();

    // 3. Immediate resend hits 60s cooldown (429)
    $this->postJson('/api/v1/account/delete/send-otp')
        ->assertStatus(429);

    // 4. Wrong OTP fails with 422 and keeps account intact
    $wrongCode = $sentCode === '000000' ? '111111' : '000000';
    $this->postJson('/api/v1/account/delete', [
        'confirmation' => 'HAPUS',
        'otp_code' => $wrongCode,
    ])->assertStatus(422);

    $this->assertDatabaseHas('users', ['id' => $user->id]);
});

test('delete account with valid OTP succeeds even when user has stock_movements and purchase_orders', function () {
    Notification::fake();

    [$tenant, $user] = makeTenantAuthenticatedUser();
    RateLimiter::clear('account-delete-otp-send:'.$user->id);
    RateLimiter::clear('account-delete-otp-verify:'.$user->id);

    $product = Product::create([
        'tenant_id' => $tenant->id,
        'name' => 'Kopi Susu',
        'sku' => 'SKU-'.uniqid(),
        'price' => 15000,
        'cost_price' => 8000,
        'stock' => 20,
        'status' => 'active',
    ]);

    DB::table('stock_movements')->insert([
        'tenant_id' => $tenant->id,
        'product_id' => $product->id,
        'user_id' => $user->id,
        'type' => 'in',
        'quantity' => 10,
        'stock_before' => 10,
        'stock_after' => 20,
        'reason' => 'Restok awal',
        'created_at' => now(),
        'updated_at' => now(),
    ]);

    DB::table('purchase_orders')->insert([
        'tenant_id' => $tenant->id,
        'po_number' => 'PO-'.uniqid(),
        'user_id' => $user->id,
        'order_date' => now()->toDateString(),
        'total_amount' => 80000,
        'status' => 'pending',
        'created_at' => now(),
        'updated_at' => now(),
    ]);

    $this->postJson('/api/v1/account/delete/send-otp')->assertOk();

    $sentCode = null;
    Notification::assertSentTo(
        $user,
        AccountDeletionOtpNotification::class,
        function (AccountDeletionOtpNotification $notification) use (&$sentCode) {
            $sentCode = $notification->code;

            return true;
        },
    );

    $this->postJson('/api/v1/account/delete', [
        'confirmation' => 'HAPUS',
        'otp_code' => $sentCode,
        'reason' => 'Tidak digunakan lagi',
    ])->assertOk()
        ->assertJsonPath('message', 'Akun Anda berhasil dihapus secara permanen.');

    $this->assertDatabaseMissing('users', ['id' => $user->id]);
    $this->assertDatabaseMissing('tenant_users', ['user_id' => $user->id]);
    // History rows are preserved with user_id set to null instead of crashing on FK constraint
    $this->assertDatabaseHas('stock_movements', [
        'tenant_id' => $tenant->id,
        'product_id' => $product->id,
        'user_id' => null,
    ]);
    $this->assertDatabaseHas('purchase_orders', [
        'tenant_id' => $tenant->id,
        'user_id' => null,
    ]);
});
