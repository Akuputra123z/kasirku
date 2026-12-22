<?php

declare(strict_types=1);

namespace App\Http\Controllers\Seo;

use App\Http\Controllers\Controller;
use App\Models\Product;
use App\Models\Tenant;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Cache;

class SitemapController extends Controller
{
    public function index(): Response
    {
        $xml = Cache::remember('seo:sitemap:v1', 3600, function (): string {
            $baseUrl = rtrim((string) config('app.url', 'https://mejakas.com'), '/');
            $now = now()->toAtomString();

            $urls = [
                ['loc' => $baseUrl.'/', 'lastmod' => $now, 'changefreq' => 'daily', 'priority' => '1.0'],
                ['loc' => $baseUrl.'/all-products', 'lastmod' => $now, 'changefreq' => 'daily', 'priority' => '0.9'],
                ['loc' => $baseUrl.'/stores', 'lastmod' => $now, 'changefreq' => 'daily', 'priority' => '0.9'],
                ['loc' => $baseUrl.'/flash-sale', 'lastmod' => $now, 'changefreq' => 'hourly', 'priority' => '0.8'],
                ['loc' => $baseUrl.'/ppob', 'lastmod' => $now, 'changefreq' => 'daily', 'priority' => '0.9'],
                ['loc' => $baseUrl.'/privacy-policy', 'lastmod' => $now, 'changefreq' => 'monthly', 'priority' => '0.3'],
            ];

            $stores = Tenant::where('subscription_status', 'active')
                ->whereNotNull('slug')
                ->latest('updated_at')
                ->take(300)
                ->get(['slug', 'updated_at']);

            foreach ($stores as $store) {
                $urls[] = [
                    'loc' => $baseUrl.'/store/'.rawurlencode((string) $store->slug),
                    'lastmod' => $store->updated_at?->toAtomString() ?? $now,
                    'changefreq' => 'daily',
                    'priority' => '0.8',
                ];
            }

            $products = Product::visibleOnline()
                ->with('tenant:id,slug')
                ->latest('updated_at')
                ->take(1000)
                ->get(['id', 'tenant_id', 'slug', 'updated_at']);

            foreach ($products as $product) {
                if (! $product->tenant?->slug) {
                    continue;
                }
                $productSlug = $product->slug ?: (string) $product->id;
                $urls[] = [
                    'loc' => $baseUrl.'/store/'.rawurlencode((string) $product->tenant->slug).'/products/'.rawurlencode((string) $productSlug),
                    'lastmod' => $product->updated_at?->toAtomString() ?? $now,
                    'changefreq' => 'weekly',
                    'priority' => '0.7',
                ];
            }

            $lines = [
                '<?xml version="1.0" encoding="UTF-8"?>',
                '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">',
            ];

            foreach ($urls as $u) {
                $lines[] = '  <url>';
                $lines[] = '    <loc>'.e($u['loc']).'</loc>';
                $lines[] = '    <lastmod>'.e($u['lastmod']).'</lastmod>';
                $lines[] = '    <changefreq>'.e($u['changefreq']).'</changefreq>';
                $lines[] = '    <priority>'.e($u['priority']).'</priority>';
                $lines[] = '  </url>';
            }

            $lines[] = '</urlset>';

            return implode("\n", $lines);
        });

        return response($xml, 200, [
            'Content-Type' => 'application/xml; charset=utf-8',
            'Cache-Control' => 'public, max-age=3600',
        ]);
    }
}
