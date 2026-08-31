<?php

use App\Models\AppSetting;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\Models\Role;
use Spatie\Permission\PermissionRegistrar;
use Inertia\Testing\AssertableInertia as Assert;

beforeEach(function () {
    app(PermissionRegistrar::class)->forgetCachedPermissions();

    // Ensure central context & permissions are setup
    Permission::firstOrCreate(['name' => 'manage-tenants', 'guard_name' => 'web']);
    $role = Role::firstOrCreate(['name' => 'super-admin', 'guard_name' => 'web']);
    $role->givePermissionTo('manage-tenants');

    $this->superAdmin = User::factory()->create();
    $this->superAdmin->assignRole('super-admin');
});

test('super admin can access the banner management page', function () {
    AppSetting::set('landing_page_banner', json_encode([
        [
            'id' => 'banner-1',
            'type' => 'url',
            'value' => 'https://example.com/banner1.jpg'
        ]
    ]));

    $response = $this->actingAs($this->superAdmin)
        ->get(route('admin.banner.show'));

    $response->assertOk();
    $response->assertInertia(fn (Assert $page) => $page
        ->component('admin/banner')
        ->has('banners', 1, fn (Assert $banner) => $banner
            ->where('id', 'banner-1')
            ->where('type', 'url')
            ->where('url', 'https://example.com/banner1.jpg')
            ->etc()
        )
    );
});

test('super admin can update the banners list', function () {
    $response = $this->actingAs($this->superAdmin)
        ->patch(route('admin.banner.update'), [
            'banners' => [
                [
                    'id' => 'banner-1',
                    'type' => 'url',
                    'url' => 'https://example.com/new-banner.jpg',
                ]
            ]
        ]);

    $response->assertRedirect();
    $response->assertSessionHasNoErrors();
    
    $saved = AppSetting::get('landing_page_banner');
    $decoded = json_decode($saved, true);
    expect($decoded)->toHaveCount(1);
    expect($decoded[0]['value'])->toBe('https://example.com/new-banner.jpg');
});

test('super admin can disable/empty the banners', function () {
    AppSetting::set('landing_page_banner', json_encode([
        [
            'id' => 'banner-1',
            'type' => 'url',
            'value' => 'https://example.com/some-banner.jpg'
        ]
    ]));

    $response = $this->actingAs($this->superAdmin)
        ->patch(route('admin.banner.update'), [
            'banners' => [],
        ]);

    $response->assertRedirect();
    $response->assertSessionHasNoErrors();
    expect(AppSetting::get('landing_page_banner'))->toBeNull();
});

test('super admin can upload a banner image file in the array', function () {
    Storage::fake('public');

    $file = UploadedFile::fake()->image('test_banner.jpg', 800, 600);

    $response = $this->actingAs($this->superAdmin)
        ->patch(route('admin.banner.update'), [
            'banners' => [
                [
                    'id' => 'banner-file-1',
                    'type' => 'upload',
                    'file' => $file,
                ]
            ]
        ]);

    $response->assertRedirect();
    $response->assertSessionHasNoErrors();
    
    $saved = AppSetting::get('landing_page_banner');
    $decoded = json_decode($saved, true);
    expect($decoded)->toHaveCount(1);
    
    $bannerPath = $decoded[0]['value'];
    expect($bannerPath)->not->toBeNull();
    expect($bannerPath)->not->toContain('http');
    
    Storage::disk('public')->assertExists($bannerPath);
});

test('regular user cannot access the banner management page', function () {
    $regularUser = User::factory()->create();

    $response = $this->actingAs($regularUser)
        ->get(route('admin.banner.show'));

    $response->assertForbidden();
});
