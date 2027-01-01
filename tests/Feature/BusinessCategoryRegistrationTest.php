<?php

use App\Models\Category;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use App\Support\BusinessCategories;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Laravel\Sanctum\Sanctum;

uses(RefreshDatabase::class);

test('registering a store saves business_category and seeds preset product categories', function () {
    Notification::fake();

    $email = 'fnb-owner-'.uniqid().'@mejakas.test';

    $this->postJson('/api/v1/auth/register', [
        'store_name' => 'Kedai Kopi Senja',
        'business_category' => 'fnb',
        'name' => 'Budi Santoso',
        'email' => $email,
        'password' => 'Password123',
    ])->assertCreated()
        ->assertJsonPath('requires_verification', true);

    $tenant = Tenant::where('name', 'Kedai Kopi Senja')->firstOrFail();
    expect($tenant->business_category)->toBe('fnb');

    $seededNames = Category::where('tenant_id', $tenant->id)
        ->pluck('name')
        ->all();

    expect($seededNames)->toEqualCanonicalizing(
        BusinessCategories::all()['fnb']['default_categories'],
    );
});

test('store owner can update business_category via store profile API', function () {
    $tenant = Tenant::create([
        'name' => 'Konter Jaya',
        'slug' => 'konter-jaya-'.uniqid(),
        'business_category' => 'retail',
        'status' => 'active',
    ]);

    $user = User::factory()->create();
    TenantUser::create([
        'tenant_id' => $tenant->id,
        'user_id' => $user->id,
        'role' => 'owner',
        'is_active' => true,
    ]);

    Sanctum::actingAs($user);

    $this->putJson('/api/v1/store/profile', [
        'name' => 'Konter Jaya Cell',
        'business_category' => 'ppob_counter',
    ])->assertOk()
        ->assertJsonPath('store.business_category', 'ppob_counter');

    expect($tenant->fresh()->business_category)->toBe('ppob_counter');
});

test('invalid business_category is rejected with 422', function () {
    $this->postJson('/api/v1/auth/register', [
        'store_name' => 'Toko Aneh',
        'business_category' => 'invalid_category',
        'name' => 'Tester',
        'email' => 'invalid-'.uniqid().'@mejakas.test',
        'password' => 'Password123',
    ])->assertStatus(422)
        ->assertJsonValidationErrors(['business_category']);
});

test('web store registration saves business_category and seeds preset categories', function () {
    Notification::fake();

    $email = 'web-service-'.uniqid().'@mejakas.test';

    $this->post('/register/store', [
        'store_name' => 'Laundry Kilat Bersih',
        'business_category' => 'service',
        'name' => 'Siti Rahma',
        'email' => $email,
        'password' => 'Password123',
        'password_confirmation' => 'Password123',
    ])->assertRedirect('/email/verify');

    $tenant = Tenant::where('name', 'Laundry Kilat Bersih')->firstOrFail();
    expect($tenant->business_category)->toBe('service');

    $seededNames = Category::where('tenant_id', $tenant->id)
        ->pluck('name')
        ->all();

    expect($seededNames)->toEqualCanonicalizing(
        BusinessCategories::all()['service']['default_categories'],
    );
});
