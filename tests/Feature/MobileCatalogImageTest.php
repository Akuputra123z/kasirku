<?php

use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;

it('uploads, replaces, and removes product image via mobile catalog api', function () {
    Storage::fake('public');

    $tenant = Tenant::factory()->create([
        'subscription_status' => 'active',
    ]);
    $user = User::factory()->storeOwner($tenant)->create();

    Sanctum::actingAs($user);

    // 1. Tambah produk dengan foto
    $createRes = $this->post('/api/v1/catalog/products', [
        'name' => 'Headset Gaming Pro',
        'price' => 150000,
        'stock' => 10,
        'image' => UploadedFile::fake()->image('headset.jpg', 400, 400),
    ], ['Accept' => 'application/json'])->assertCreated();

    $productId = $createRes->json('product.id');
    $product = Product::findOrFail($productId);

    expect($product->image)->not->toBeNull();
    expect($product->image)->toStartWith("products/{$tenant->id}/");
    expect($createRes->json('product.image_url'))->toContain('/storage/products/');
    Storage::disk('public')->assertExists($product->image);

    $oldImage = $product->image;

    // 2. Update produk dengan foto baru (method spoofing _method=PUT via multipart POST)
    $this->post("/api/v1/catalog/products/{$product->id}", [
        '_method' => 'PUT',
        'name' => 'Headset Gaming Pro V2',
        'price' => 175000,
        'stock' => 12,
        'image' => UploadedFile::fake()->image('headset-v2.png', 400, 400),
    ], ['Accept' => 'application/json'])->assertOk();

    $product->refresh();
    expect($product->image)->not->toBe($oldImage);
    Storage::disk('public')->assertMissing($oldImage);
    Storage::disk('public')->assertExists($product->image);

    $secondImage = $product->image;

    // 3. Hapus foto produk
    $this->post("/api/v1/catalog/products/{$product->id}", [
        '_method' => 'PUT',
        'name' => 'Headset Gaming Pro V2',
        'price' => 175000,
        'stock' => 12,
        'remove_image' => 1,
    ], ['Accept' => 'application/json'])->assertOk();

    $product->refresh();
    expect($product->image)->toBeNull();
    Storage::disk('public')->assertMissing($secondImage);
});
