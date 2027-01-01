<?php

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\RateLimiter;
use Spatie\Activitylog\Models\Activity;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\Models\Role;

uses(RefreshDatabase::class);

function createAdminForSecurityTest(string $email = 'boss@mejakas.com', string $password = 'StrongPass!2027'): User
{
    $perm = Permission::firstOrCreate(['name' => 'manage-tenants', 'guard_name' => 'web']);
    $role = Role::firstOrCreate(['name' => 'super-admin', 'guard_name' => 'web']);
    $role->givePermissionTo($perm);

    $user = User::factory()->create([
        'email' => $email,
        'password' => Hash::make($password),
        'email_verified_at' => now(),
    ]);
    $user->assignRole($role);

    return $user;
}

test('admin login uses identical error message for wrong password and non-admin user (anti-enumeration)', function () {
    config(['turnstile.site_key' => '', 'turnstile.secret_key' => '']);

    $regular = User::factory()->create([
        'email' => 'toko@mejakas.com',
        'password' => Hash::make('ValidPass123'),
        'email_verified_at' => now(),
    ]);

    $this->post('/admin/login', [
        'email' => $regular->email,
        'password' => 'ValidPass123',
    ])->assertSessionHasErrors(['email' => 'Email atau password salah.']);

    $this->post('/admin/login', [
        'email' => 'tidak-ada@mejakas.com',
        'password' => 'WrongPass123',
    ])->assertSessionHasErrors(['email' => 'Email atau password salah.']);

    expect(Activity::where('log_name', 'admin_security')->where('event', 'admin_login_failed')->count())
        ->toBe(2);
});

test('admin login enforces fail-closed Cloudflare Turnstile verification when enabled', function () {
    config([
        'turnstile.site_key' => '0x4AAAAAACLsBY9Vq9g10iln',
        'turnstile.secret_key' => 'test-secret-key',
        'turnstile.hostnames' => ['mejakas.com'],
    ]);

    $admin = createAdminForSecurityTest();

    // 1. Missing token -> blocked
    $this->post('/admin/login', [
        'email' => $admin->email,
        'password' => 'StrongPass!2027',
    ])->assertSessionHasErrors('cf_turnstile_response');

    // 2. Hostname mismatch -> fail closed, 3. Valid response -> login succeeds
    Http::fake([
        'https://challenges.cloudflare.com/turnstile/v0/siteverify' => Http::sequence()
            ->push([
                'success' => true,
                'action' => 'admin_login',
                'hostname' => 'evil-clone.com',
            ], 200)
            ->push([
                'success' => true,
                'action' => 'admin_login',
                'hostname' => 'mejakas.com',
            ], 200),
    ]);

    $this->post('/admin/login', [
        'email' => $admin->email,
        'password' => 'StrongPass!2027',
        'cf_turnstile_response' => 'fake-token-1',
    ])->assertSessionHasErrors('cf_turnstile_response');

    $this->post('/admin/login', [
        'email' => $admin->email,
        'password' => 'StrongPass!2027',
        'cf_turnstile_response' => 'valid-token-123',
    ])->assertRedirect('/admin/tenant-analytics');

    $this->assertAuthenticatedAs($admin);
    expect(Activity::where('log_name', 'admin_security')->where('event', 'admin_login_success')->count())
        ->toBe(1);
});

test('admin login locks out after 5 failed attempts', function () {
    config(['turnstile.site_key' => '', 'turnstile.secret_key' => '']);
    $admin = createAdminForSecurityTest('locktest@mejakas.com');

    $key = 'admin-login:'.hash('sha256', 'locktest@mejakas.com|127.0.0.1');
    RateLimiter::clear($key);

    for ($i = 0; $i < 5; $i++) {
        $this->post('/admin/login', [
            'email' => $admin->email,
            'password' => 'WrongPassword',
        ])->assertSessionHasErrors('email');
    }

    // 6th attempt is locked out (HTTP 429 or validation redirect) even with the right password
    $response = $this->post('/admin/login', [
        'email' => $admin->email,
        'password' => 'StrongPass!2027',
    ]);

    expect(in_array($response->status(), [302, 429], true))->toBeTrue();
    $this->assertGuest();
});

test('idle admin session expires after configured timeout', function () {
    config(['turnstile.admin_idle_timeout_minutes' => 30]);
    $admin = createAdminForSecurityTest('idle@mejakas.com');

    $this->actingAs($admin)
        ->withSession(['admin_last_activity_at' => now()->subMinutes(45)->timestamp])
        ->get('/admin/tenant-analytics')
        ->assertRedirect('/admin/login');

    $this->assertGuest();
});

test('store web login (/login) enforces fail-closed Cloudflare Turnstile verification when enabled', function () {
    config([
        'turnstile.site_key' => '0x4AAAAAACLsBY9Vq9g10iln',
        'turnstile.secret_key' => 'test-secret-key',
        'turnstile.hostnames' => ['mejakas.com'],
    ]);

    $owner = User::factory()->create([
        'email' => 'toko-turnstile@mejakas.com',
        'password' => Hash::make('OwnerPass!2027'),
        'email_verified_at' => now(),
    ]);

    // Missing token -> blocked
    $this->post('/login', [
        'email' => $owner->email,
        'password' => 'OwnerPass!2027',
    ])->assertSessionHasErrors('cf_turnstile_response');

    $this->assertGuest();

    // Valid token -> succeeds
    Http::fake([
        'https://challenges.cloudflare.com/turnstile/v0/siteverify' => Http::response([
            'success' => true,
            'action' => 'login',
            'hostname' => 'mejakas.com',
        ], 200),
    ]);

    $this->post('/login', [
        'email' => $owner->email,
        'password' => 'OwnerPass!2027',
        'cf_turnstile_response' => 'valid-store-token',
    ])->assertRedirect();

    $this->assertAuthenticatedAs($owner);
});
