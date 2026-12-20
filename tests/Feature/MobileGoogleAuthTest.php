<?php

use App\Models\Tenant;
use App\Models\User;
use Illuminate\Support\Facades\Http;

it('returns google client config for mobile sign-in', function () {
    config()->set('services.google.client_id', 'test-google-client-id.apps.googleusercontent.com');

    $this->getJson('/api/v1/auth/google-config')
        ->assertOk()
        ->assertJson([
            'enabled' => true,
            'client_id' => 'test-google-client-id.apps.googleusercontent.com',
        ]);
});

it('authenticates an existing store user with a valid google id_token', function () {
    config()->set('services.google.client_id', 'test-google-client-id.apps.googleusercontent.com');

    $tenant = Tenant::factory()->create(['subscription_status' => 'active']);
    $user = User::factory()->storeOwner($tenant)->create([
        'email' => 'owner-google@mejakas.com',
    ]);

    Http::fake([
        'https://oauth2.googleapis.com/tokeninfo*' => Http::response([
            'aud' => 'test-google-client-id.apps.googleusercontent.com',
            'email' => 'owner-google@mejakas.com',
            'email_verified' => 'true',
            'name' => 'Owner Google',
        ], 200),
    ]);

    $response = $this->postJson('/api/v1/auth/google', [
        'id_token' => 'valid-mock-id-token',
        'device_name' => 'mejakas-android',
    ])->assertOk();

    expect($response->json('token'))->toBeString()->not->toBeEmpty();
    expect($response->json('user.email'))->toBe($user->email);
    expect($response->json('store.id'))->toBe($tenant->id);
});

it('rejects google id_token with mismatched audience or unregistered email', function () {
    config()->set('services.google.client_id', 'expected-client-id.apps.googleusercontent.com');

    Http::fake([
        'https://oauth2.googleapis.com/tokeninfo*bad-aud*' => Http::response([
            'aud' => 'wrong-client-id.apps.googleusercontent.com',
            'email' => 'anyone@mejakas.com',
            'email_verified' => 'true',
        ], 200),
        'https://oauth2.googleapis.com/tokeninfo*unknown-user*' => Http::response([
            'aud' => 'expected-client-id.apps.googleusercontent.com',
            'email' => 'belum-daftar@mejakas.com',
            'email_verified' => 'true',
        ], 200),
    ]);

    $this->postJson('/api/v1/auth/google', [
        'id_token' => 'bad-aud',
    ])->assertStatus(401);

    $this->postJson('/api/v1/auth/google', [
        'id_token' => 'unknown-user',
    ])->assertStatus(404);
});

it('redirects cleanly to login when web google callback has error or missing code', function () {
    $this->get('/auth/google/callback?error=access_denied')
        ->assertRedirect('/login')
        ->assertSessionHasErrors('email');

    $this->get('/auth/google/callback')
        ->assertRedirect('/login')
        ->assertSessionHasErrors('email');
});

it('registers a new store with google_registered and logs directly into dashboard', function () {
    $response = $this->post('/register/store', [
        'name' => 'Toko Mejakas Google',
        'email' => 'toko-google@mejakas.com',
        'password' => 'password123',
        'password_confirmation' => 'password123',
        'google_registered' => true,
    ]);

    $response->assertRedirect('/dashboard');
    $this->assertAuthenticated();

    $user = User::where('email', 'toko-google@mejakas.com')->first();
    expect($user)->not->toBeNull();
    expect($user->email_verified_at)->not->toBeNull();
});
