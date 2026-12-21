<?php

use App\Models\Tenant;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;

it('updates user profile, password, and store receipt settings via mobile api', function () {
    $tenant = Tenant::factory()->create([
        'name' => 'Toko Lama',
        'subscription_status' => 'active',
    ]);

    $user = User::factory()->storeOwner($tenant)->create([
        'name' => 'Owner Lama',
        'email' => 'owner-lama@mejakas.com',
        'password' => Hash::make('password123'),
    ]);

    Sanctum::actingAs($user);

    // 1. Update profil
    $this->putJson('/api/v1/account/profile', [
        'name' => 'Owner Baru',
        'email' => 'owner-baru@mejakas.com',
    ])->assertOk()
        ->assertJsonPath('user.name', 'Owner Baru')
        ->assertJsonPath('user.email', 'owner-baru@mejakas.com');

    // 2. Ubah kata sandi (tolak sandi lama salah, terima sandi lama benar)
    $this->putJson('/api/v1/account/password', [
        'current_password' => 'salah123',
        'password' => 'barupass123',
        'password_confirmation' => 'barupass123',
    ])->assertStatus(422);

    $this->putJson('/api/v1/account/password', [
        'current_password' => 'password123',
        'password' => 'barupass123',
        'password_confirmation' => 'barupass123',
    ])->assertOk();

    expect(Hash::check('barupass123', $user->fresh()->password))->toBeTrue();

    // 3. Update profil toko & struk
    $this->putJson('/api/v1/store/profile', [
        'name' => 'Mejakas Coffee',
        'address' => 'Jl. Sudirman No. 10',
        'phone' => '08123456789',
        'receipt_footer' => 'Sampai jumpa kembali!',
        'paper_size' => 80,
    ])->assertOk()
        ->assertJsonPath('store.name', 'Mejakas Coffee')
        ->assertJsonPath('store.receipt_footer', 'Sampai jumpa kembali!')
        ->assertJsonPath('store.paper_size', 80);

    // 4. Upload & hapus logo toko via multipart POST
    Storage::fake('public');
    $logo = UploadedFile::fake()->image('store-logo.png', 200, 200);

    $uploadRes = $this->post('/api/v1/store/profile', [
        'name' => 'Mejakas Coffee',
        'logo' => $logo,
    ])->assertOk();

    $tenant->refresh();
    expect($tenant->logo)->not->toBeNull();
    Storage::disk('public')->assertExists($tenant->logo);
    expect($uploadRes->json('store.logo_url'))->not->toBeNull();

    $oldLogo = $tenant->logo;
    $this->post('/api/v1/store/profile', [
        'remove_logo' => '1',
    ])->assertOk()
        ->assertJsonPath('store.logo_url', null);

    expect($tenant->fresh()->logo)->toBeNull();
    Storage::disk('public')->assertMissing($oldLogo);

    // 5. Hapus akun permanen in-app (tolak konfirmasi salah, terima HAPUS)
    $this->postJson('/api/v1/account/delete', [
        'confirmation' => 'SALAH',
    ])->assertStatus(422);

    $this->postJson('/api/v1/account/delete', [
        'confirmation' => 'HAPUS',
        'reason' => 'Tutup toko',
    ])->assertOk();

    expect(User::find($user->id))->toBeNull();
});
