<?php

use App\Models\Product;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use App\Services\TenantAnalyticsService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\Models\Role;

uses(RefreshDatabase::class);

function makeSuperAdmin(): User
{
    $perm = Permission::firstOrCreate(['name' => 'manage-tenants', 'guard_name' => 'web']);
    $role = Role::firstOrCreate(['name' => 'super-admin', 'guard_name' => 'web']);
    $role->givePermissionTo($perm);

    $user = User::factory()->create(['email_verified_at' => now()]);
    $user->assignRole($role);

    return $user;
}

test('guest and regular users cannot access admin tenant analytics', function () {
    $this->get('/admin/tenant-analytics')->assertRedirect();

    $regularUser = User::factory()->create(['email_verified_at' => now()]);
    $this->actingAs($regularUser)
        ->get('/admin/tenant-analytics')
        ->assertForbidden();
});

test('super admin sees accurate funnel metrics, segments, and safe whatsapp links', function () {
    $admin = makeSuperAdmin();

    // 1. Stuck tenant (0 products)
    $stuckTenant = Tenant::factory()->create([
        'name' => 'Warung Baru Macet',
        'slug' => 'warung-baru-macet',
        'phone' => '0812-3456-7890',
        'subscription_tier' => 'free',
    ]);
    $stuckOwner = User::factory()->create(['name' => 'Budi Santoso']);
    TenantUser::create([
        'user_id' => $stuckOwner->id,
        'tenant_id' => $stuckTenant->id,
        'role' => 'owner',
        'is_active' => true,
    ]);

    // 2. Active Pro tenant with products & POS transaction
    $proTenant = Tenant::factory()->create([
        'name' => 'Toko Makmur Pro',
        'slug' => 'toko-makmur-pro',
        'phone' => '085711112222',
        'subscription_tier' => 'pro',
        'subscription_expires_at' => now()->addMonths(6),
    ]);
    $proOwner = User::factory()->create(['name' => 'Siti Aminah']);
    TenantUser::create([
        'user_id' => $proOwner->id,
        'tenant_id' => $proTenant->id,
        'role' => 'owner',
        'is_active' => true,
    ]);

    $categoryId = DB::table('categories')->insertGetId([
        'tenant_id' => $proTenant->id,
        'name' => 'Sembako',
        'created_at' => now(),
        'updated_at' => now(),
    ]);

    Product::factory()->create([
        'tenant_id' => $proTenant->id,
        'category_id' => $categoryId,
        'name' => 'Beras 5kg',
        'price' => 75000,
    ]);

    DB::table('transactions')->insert([
        'tenant_id' => $proTenant->id,
        'user_id' => $proOwner->id,
        'transaction_code' => 'TRX-TEST-001',
        'subtotal_amount' => 150000,
        'discount_amount' => 0,
        'tax_amount' => 0,
        'total_amount' => 150000,
        'paid_amount' => 150000,
        'change_amount' => 0,
        'status' => 'completed',
        'created_at' => now(),
        'updated_at' => now(),
    ]);

    $response = $this->actingAs($admin)
        ->get('/admin/tenant-analytics?refresh=1');

    $response->assertOk()
        ->assertInertia(fn ($page) => $page
            ->component('admin/tenant-analytics')
            ->where('summary.kpis.total_tenants', 2)
            ->where('summary.kpis.stuck_zero_products', 1)
            ->where('summary.kpis.paid_pro_count', 1)
            ->where('summary.kpis.total_pos_trx', 1)
            ->has('tenants.data', 2)
        );

    // Filter by stuck_zero_products segment and verify safe E.164 WhatsApp URL
    $stuckResponse = $this->actingAs($admin)
        ->get('/admin/tenant-analytics?segment=stuck_zero_products');

    $stuckResponse->assertOk()
        ->assertInertia(fn ($page) => $page
            ->has('tenants.data', 1)
            ->where('tenants.data.0.name', 'Warung Baru Macet')
            ->where('tenants.data.0.stage_key', 'stuck_zero_products')
            ->where('tenants.data.0.whatsapp_url', fn ($url) => is_string($url) && str_starts_with($url, 'https://wa.me/6281234567890?text='))
        );
});

test('invalid segment or sort query parameters are rejected by validation', function () {
    $admin = makeSuperAdmin();

    $this->actingAs($admin)
        ->get('/admin/tenant-analytics?segment=drop_table_hack')
        ->assertSessionHasErrors('segment');

    $this->actingAs($admin)
        ->get('/admin/tenant-analytics?sort=invalid_sort')
        ->assertSessionHasErrors('sort');
});

test('whatsapp phone normalizer handles indonesian formats and rejects invalid input', function () {
    $svc = app(TenantAnalyticsService::class);

    expect($svc->normalizeWhatsappPhone('0812-3456-7890'))->toBe('6281234567890');
    expect($svc->normalizeWhatsappPhone('+62 813 9999 0000'))->toBe('6281399990000');
    expect($svc->normalizeWhatsappPhone('8123456789'))->toBe('628123456789');
    expect($svc->normalizeWhatsappPhone('javascript:alert(1)'))->toBeNull();
    expect($svc->normalizeWhatsappPhone('123'))->toBeNull();
});
