<?php

use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Inertia\Testing\AssertableInertia as Assert;
use Spatie\Permission\Models\Permission;

uses(RefreshDatabase::class);

it('renders upgraded Super Admin Dashboard with real analytics props and exports CSV', function () {
    Permission::firstOrCreate(['name' => 'manage-tenants', 'guard_name' => 'web']);

    $admin = User::factory()->create(['email_verified_at' => now()]);
    $admin->givePermissionTo('manage-tenants');

    Tenant::create([
        'name' => 'Toko Utama MejaKas',
        'slug' => 'toko-utama-mejakas',
        'email' => 'utama@example.com',
        'subscription_status' => 'active',
    ]);

    $this->actingAs($admin)
        ->get('/admin/dashboard?range=30')
        ->assertOk()
        ->assertInertia(fn (Assert $page) => $page
            ->component('admin/dashboard')
            ->has('kpis', 4)
            ->has('monthlySeries', 10)
            ->has('categoryDistribution', 3)
            ->has('topStores')
            ->has('topPpob')
            ->where('range', 30)
        );

    $csv = $this->actingAs($admin)
        ->get('/admin/dashboard/export?range=30')
        ->assertOk()
        ->streamedContent();

    expect($csv)->toContain('MejaKas Super Admin Dashboard Export')
        ->and($csv)->toContain('Total GMV Platform');
});

it('forbids non-admin users from accessing Super Admin Dashboard', function () {
    $user = User::factory()->create(['email_verified_at' => now()]);

    $this->actingAs($user)
        ->get('/admin/dashboard')
        ->assertForbidden();
});
