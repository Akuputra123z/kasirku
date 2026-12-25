<?php

use App\Models\AiUsageLog;
use App\Models\Category;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\PermissionRegistrar;

it('matches photographed products strictly against tenant catalog and enforces daily quota', function () {
    Cache::flush();
    app(PermissionRegistrar::class)->forgetCachedPermissions();

    config()->set('services.gemini.api_key', 'test-gemini-key');
    config()->set('services.gemini.model', 'gemini-3.5-flash-lite');
    config()->set('services.gemini.daily_limit_free', 2);
    config()->set('services.gemini.daily_limit_pro', 2);

    $tenant = Tenant::factory()->create([
        'name' => 'Warung Vision',
        'subscription_status' => 'active',
        'subscription_tier' => 'free',
    ]);
    Permission::firstOrCreate(['name' => 'manage-pos', 'guard_name' => 'web']);
    $owner = User::factory()->storeOwner($tenant)->create();
    $owner->givePermissionTo('manage-pos');
    Sanctum::actingAs($owner);

    $cat = Category::factory()->create(['tenant_id' => $tenant->id, 'name' => 'Makanan']);
    $indomie = Product::create([
        'tenant_id' => $tenant->id,
        'category_id' => $cat->id,
        'name' => 'Indomie Goreng Original',
        'sku' => 'IND-01',
        'price' => 3500,
        'cost_price' => 2800,
        'stock' => 20,
        'status' => 'active',
    ]);
    $aqua = Product::create([
        'tenant_id' => $tenant->id,
        'category_id' => $cat->id,
        'name' => 'Aqua 600ml',
        'sku' => 'AQU-600',
        'price' => 4000,
        'cost_price' => 2500,
        'stock' => 15,
        'status' => 'active',
    ]);

    Http::fake([
        'https://generativelanguage.googleapis.com/*' => Http::response([
            'candidates' => [
                [
                    'content' => [
                        'parts' => [
                            [
                                'text' => json_encode([
                                    'items' => [
                                        ['product_id' => $indomie->id, 'quantity' => 2, 'confidence' => 0.94, 'reason' => 'Kemasan Indomie Goreng terlihat jelas'],
                                        ['product_id' => $aqua->id, 'quantity' => 1, 'confidence' => 0.82, 'reason' => 'Botol Aqua 600ml'],
                                        ['product_id' => 999999, 'quantity' => 1, 'confidence' => 0.99, 'reason' => 'ID palsu harus dibuang'],
                                    ],
                                    'unmatched_labels' => ['Kerupuk Putih'],
                                ]),
                            ],
                        ],
                    ],
                ],
            ],
            'usageMetadata' => [
                'promptTokenCount' => 420,
                'candidatesTokenCount' => 65,
            ],
        ], 200),
    ]);

    $img = UploadedFile::fake()->image('meja.jpg', 640, 480);

    $this->postJson('/api/v1/pos/ai-scan', ['image' => $img])
        ->assertOk()
        ->assertJsonCount(2, 'matched_items')
        ->assertJsonPath('matched_items.0.product_id', $indomie->id)
        ->assertJsonPath('matched_items.0.quantity', 2)
        ->assertJsonPath('matched_items.0.price', 3500)
        ->assertJsonPath('matched_items.0.auto_selected', true)
        ->assertJsonPath('matched_items.1.product_id', $aqua->id)
        ->assertJsonPath('unmatched_labels.0', 'Kerupuk Putih')
        ->assertJsonPath('quota.used', 1)
        ->assertJsonPath('quota.limit', 2)
        ->assertJsonPath('quota.remaining', 1);

    expect(AiUsageLog::count())->toBe(1);

    // Scan ke-2 masih boleh
    $this->postJson('/api/v1/pos/ai-scan', [
        'image' => UploadedFile::fake()->image('meja2.jpg', 640, 480),
    ])->assertOk()
        ->assertJsonPath('quota.remaining', 0);

    // Scan ke-3 melebihi kuota harian (2/hari) -> 422
    $this->postJson('/api/v1/pos/ai-scan', [
        'image' => UploadedFile::fake()->image('meja3.jpg', 640, 480),
    ])->assertStatus(422);
});
