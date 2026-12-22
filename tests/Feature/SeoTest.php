<?php

use App\Models\Category;
use App\Models\Product;
use App\Models\Tenant;
use Illuminate\Foundation\Testing\RefreshDatabase;

uses(RefreshDatabase::class);

it('serves valid dynamic XML sitemap with public pages, stores, and products', function () {
    $tenant = Tenant::create([
        'name' => 'Warung Kopi Nusantara',
        'slug' => 'warung-kopi-nusantara',
        'email' => 'kopi@example.com',
        'subscription_status' => 'active',
    ]);

    $category = Category::create([
        'tenant_id' => $tenant->id,
        'name' => 'Minuman',
    ]);

    Product::create([
        'tenant_id' => $tenant->id,
        'category_id' => $category->id,
        'name' => 'Kopi Arabika Gayo',
        'slug' => 'kopi-arabika-gayo',
        'sku' => 'KOPI-01',
        'price' => 25000,
        'cost_price' => 15000,
        'stock' => 20,
        'status' => 'active',
        'visible_online' => true,
    ]);

    $response = $this->get('/sitemap.xml');

    $response->assertOk()
        ->assertHeader('Content-Type', 'application/xml; charset=utf-8')
        ->assertSee('<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">', false)
        ->assertSee('/store/warung-kopi-nusantara', false)
        ->assertSee('/store/warung-kopi-nusantara/products/kopi-arabika-gayo', false)
        ->assertSee('/ppob', false);
});

it('renders server-side SEO meta tags, canonical link, and Schema.org JSON-LD on landing page', function () {
    $response = $this->get('/');

    $response->assertOk()
        ->assertSee('<link rel="canonical"', false)
        ->assertSee('application/ld+json', false)
        ->assertSee('SoftwareApplication', false)
        ->assertSee('SearchAction', false)
        ->assertSee('og:locale" content="id_ID"', false);
});

it('configures robots.txt with sitemap and blocks private paths', function () {
    $robots = file_get_contents(public_path('robots.txt'));

    expect($robots)->toContain('Sitemap: https://mejakas.com/sitemap.xml')
        ->and($robots)->toContain('Disallow: /admin')
        ->and($robots)->toContain('Disallow: /dashboard')
        ->and($robots)->toContain('Disallow: /store-ppob')
        ->and($robots)->toContain('Disallow: /api');
});
