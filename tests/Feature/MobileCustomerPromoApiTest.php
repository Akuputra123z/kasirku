<?php

use App\Models\Tenant;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

it('manages customers, customer transactions, and promos via mobile api', function () {
    $tenant = Tenant::factory()->create([
        'name' => 'Mejakas Coffee',
        'subscription_status' => 'active',
    ]);

    $user = User::factory()->storeOwner($tenant)->create();
    Sanctum::actingAs($user);

    // 1. Customer CRUD
    $createdCustomer = $this->postJson('/api/v1/customers', [
        'name' => 'Budi Santoso',
        'phone' => '081234567890',
        'email' => 'budi@example.com',
        'address' => 'Jl. Merdeka No. 1',
    ])->assertCreated()
        ->assertJsonPath('customer.name', 'Budi Santoso');

    $customerId = $createdCustomer->json('customer.id');

    $this->getJson('/api/v1/customers?search=Budi')
        ->assertOk()
        ->assertJsonCount(1, 'customers')
        ->assertJsonPath('customers.0.id', $customerId);

    $this->putJson("/api/v1/customers/{$customerId}", [
        'name' => 'Budi Wijaya',
        'phone' => '081299998888',
    ])->assertOk()
        ->assertJsonPath('customer.name', 'Budi Wijaya');

    $this->getJson("/api/v1/customers/transactions?customer_id={$customerId}")
        ->assertOk()
        ->assertJsonStructure(['transactions']);

    $this->deleteJson("/api/v1/customers/{$customerId}")
        ->assertOk();

    // 2. Promo CRUD
    $createdPromo = $this->postJson('/api/v1/promos', [
        'code' => 'hemat20',
        'name' => 'Diskon Akhir Pekan',
        'type' => 'percentage',
        'value' => 20,
        'min_order_amount' => 50000,
        'max_discount' => 25000,
        'is_active' => true,
    ])->assertCreated()
        ->assertJsonPath('promo.code', 'HEMAT20')
        ->assertJsonPath('promo.value', 20);

    $promoId = $createdPromo->json('promo.id');

    $this->getJson('/api/v1/promos?search=HEMAT')
        ->assertOk()
        ->assertJsonCount(1, 'promos');

    $this->putJson("/api/v1/promos/{$promoId}", [
        'is_active' => false,
    ])->assertOk()
        ->assertJsonPath('promo.is_active', false);

    $this->deleteJson("/api/v1/promos/{$promoId}")
        ->assertOk();
});
