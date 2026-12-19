<?php

use App\Models\Category;
use App\Models\Tenant;
use App\Models\User;
use Laravel\Sanctum\Sanctum;
use Spatie\Permission\Models\Role;

it('bumps sync state across mobile api and web endpoint when tenant data changes', function () {
    $tenant = Tenant::factory()->create([
        'subscription_status' => 'active',
    ]);

    $user = User::factory()->storeOwner($tenant)->create([
        'email_verified_at' => now(),
    ]);

    $role = Role::firstOrCreate(['name' => 'owner', 'guard_name' => 'web']);
    $user->assignRole($role);

    Sanctum::actingAs($user);

    $initialApi = $this->getJson('/api/v1/sync-state')
        ->assertOk()
        ->json();

    expect($initialApi['tenant_id'])->toBe($tenant->id);
    expect($initialApi['version'])->toBeInt();

    // Simulasikan perubahan data katalog dari Mobile
    Category::create([
        'tenant_id' => $tenant->id,
        'name' => 'Minuman Sync Test',
    ]);

    $afterApi = $this->getJson('/api/v1/sync-state')
        ->assertOk()
        ->json();

    expect($afterApi['version'])->toBeGreaterThan($initialApi['version']);
    expect($afterApi['catalog'])->toBe($afterApi['version']);

    // Pastikan website endpoint membaca versi yang sama
    $afterWeb = $this->actingAs($user)
        ->getJson('/sync-state')
        ->assertOk()
        ->json();

    expect($afterWeb['version'])->toBe($afterApi['version']);
    expect($afterWeb['catalog'])->toBe($afterApi['catalog']);
});
