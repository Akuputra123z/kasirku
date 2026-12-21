<?php

use App\Models\Tenant;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

it('manages store staff via mobile api with role protection', function () {
    $tenant = Tenant::factory()->create([
        'name' => 'Mejakas Bakery',
        'subscription_status' => 'active',
    ]);

    $owner = User::factory()->storeOwner($tenant)->create([
        'name' => 'Pemilik Toko',
        'email' => 'owner@mejakas.com',
    ]);

    Sanctum::actingAs($owner);

    // 1. Create staff
    $created = $this->postJson('/api/v1/staff', [
        'name' => 'Rina Kasir',
        'email' => 'rina@mejakas.com',
        'password' => 'password123',
        'role' => 'cashier',
    ])->assertCreated()
        ->assertJsonPath('staff.name', 'Rina Kasir')
        ->assertJsonPath('staff.role', 'cashier');

    $staffId = $created->json('staff.id');

    // 2. List staff
    $this->getJson('/api/v1/staff')
        ->assertOk()
        ->assertJsonPath('can_manage', true)
        ->assertJsonCount(2, 'staff');

    // 3. Update staff & deactivate
    $this->putJson("/api/v1/staff/{$staffId}", [
        'name' => 'Rina Senior Kasir',
        'role' => 'admin',
        'is_active' => false,
    ])->assertOk()
        ->assertJsonPath('staff.name', 'Rina Senior Kasir')
        ->assertJsonPath('staff.is_active', false);

    // 4. Cannot delete self
    $this->deleteJson("/api/v1/staff/{$owner->id}")
        ->assertStatus(422);

    // 5. Delete staff
    $this->deleteJson("/api/v1/staff/{$staffId}")
        ->assertOk();
});
