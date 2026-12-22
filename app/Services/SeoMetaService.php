<?php

declare(strict_types=1);

namespace App\Services;

use Illuminate\Http\Request;

class SeoMetaService
{
    /**
     * Bangun metadata SEO server-rendered + Schema.org JSON-LD berdasarkan komponen Inertia & props.
     *
     * @param  array<string, mixed>  $page
     * @return array{
     *     title: string,
     *     description: string,
     *     canonical: string,
     *     robots: string,
     *     og_type: string,
     *     og_image: string,
     *     json_ld: array<int, array<string, mixed>>
     * }
     */
    public static function forPage(array $page, ?Request $request = null): array
    {
        $request ??= request();
        $component = (string) ($page['component'] ?? '');
        $props = is_array($page['props'] ?? null) ? $page['props'] : [];

        $baseUrl = rtrim((string) config('app.url', 'https://mejakas.com'), '/');
        $canonical = $request->url();
        $defaultImage = asset('og-image.png');

        $title = 'Mejakas — Aplikasi Kasir POS UMKM, Marketplace & PPOB';
        $description = 'Aplikasi kasir POS digital untuk UMKM Indonesia. Kelola stok, cetak struk Bluetooth, laporan laba otomatis, jual pulsa & token PLN, serta toko online terintegrasi.';
        $ogType = 'website';
        $ogImage = $defaultImage;
        $robots = 'index, follow, max-image-preview:large, max-snippet:-1';
        $jsonLd = [];

        $isPrivate = str_starts_with($component, 'admin/')
            || str_starts_with($component, 'tenant/')
            || str_starts_with($component, 'settings/')
            || str_starts_with($component, 'auth/')
            || in_array($component, [
                'dashboard',
                'suspended',
                'marketplace/cart',
                'marketplace/checkout',
                'marketplace/orders',
                'marketplace/order-detail',
                'marketplace/customer-dashboard',
                'marketplace/payment-selection',
                'marketplace/login',
                'marketplace/register',
                'marketplace/forgot-password',
                'marketplace/reset-password',
            ], true)
            || str_starts_with($component, 'marketplace/chat/');

        if ($isPrivate) {
            $robots = 'noindex, nofollow';
        }

        if ($component === 'marketplace/landing' || $component === 'welcome') {
            $jsonLd[] = [
                '@context' => 'https://schema.org',
                '@type' => 'WebSite',
                'name' => 'Mejakas',
                'url' => $baseUrl,
                'potentialAction' => [
                    '@type' => 'SearchAction',
                    'target' => $baseUrl.'/all-products?search={search_term_string}',
                    'query-input' => 'required name=search_term_string',
                ],
            ];
            $jsonLd[] = [
                '@context' => 'https://schema.org',
                '@type' => 'SoftwareApplication',
                'name' => 'MejaKas - Kasir POS & PPOB',
                'applicationCategory' => 'BusinessApplication',
                'operatingSystem' => 'Android, Web',
                'url' => $baseUrl,
                'description' => $description,
                'offers' => [
                    '@type' => 'Offer',
                    'price' => '0',
                    'priceCurrency' => 'IDR',
                ],
            ];
        } elseif ($component === 'marketplace/product' && is_array($props['product'] ?? null)) {
            $p = $props['product'];
            $storeName = (string) ($p['tenant']['name'] ?? $props['store']['name'] ?? 'Mejakas');
            $pName = (string) ($p['name'] ?? 'Produk');
            $pPrice = (int) round((float) ($p['display_price'] ?? $p['price'] ?? 0));
            $pDesc = trim(strip_tags((string) ($p['description'] ?? '')));

            $title = "{$pName} — Beli di {$storeName} | Mejakas";
            $description = $pDesc !== ''
                ? mb_substr($pDesc, 0, 155)
                : "Beli {$pName} harga Rp ".number_format($pPrice, 0, ',', '.')." di {$storeName} melalui Mejakas Marketplace.";
            $ogType = 'product';
            if (! empty($p['image_url'])) {
                $ogImage = (string) $p['image_url'];
            }

            $jsonLd[] = [
                '@context' => 'https://schema.org',
                '@type' => 'Product',
                'name' => $pName,
                'image' => [$ogImage],
                'description' => $description,
                'offers' => [
                    '@type' => 'Offer',
                    'url' => $canonical,
                    'priceCurrency' => 'IDR',
                    'price' => $pPrice,
                    'availability' => ((int) ($p['stock'] ?? 1)) > 0
                        ? 'https://schema.org/InStock'
                        : 'https://schema.org/OutOfStock',
                ],
            ];
        } elseif ($component === 'marketplace/store' && is_array($props['store'] ?? null)) {
            $s = $props['store'];
            $sName = (string) ($s['name'] ?? 'Toko UMKM');
            $sCity = (string) ($s['city'] ?? '');
            $sDesc = trim((string) ($s['store_description'] ?? ''));

            $title = "{$sName}".($sCity !== '' ? " ({$sCity})" : '').' — Toko Resmi di Mejakas';
            $description = $sDesc !== ''
                ? mb_substr($sDesc, 0, 155)
                : "Belanja produk terbaik dari {$sName} dengan pembayaran QRIS & Virtual Account di Mejakas.";
            if (! empty($s['logo_url'])) {
                $ogImage = (string) $s['logo_url'];
            }

            $jsonLd[] = [
                '@context' => 'https://schema.org',
                '@type' => 'Store',
                'name' => $sName,
                'url' => $canonical,
                'image' => $ogImage,
                'description' => $description,
            ];
        } elseif (str_starts_with($component, 'marketplace/ppob/')) {
            $title = 'Beli Pulsa, Paket Data & Token Listrik PLN Murah — Mejakas';
            $description = 'Isi ulang pulsa semua operator, paket data, voucher, dan token listrik PLN prabayar 24 jam otomatis dengan QRIS & Virtual Account di Mejakas.';
        } elseif ($component === 'marketplace/stores') {
            $title = 'Daftar Toko UMKM Terpercaya — Mejakas Marketplace';
            $description = 'Temukan ratusan toko UMKM pilihan di Mejakas Marketplace. Belanja mudah, cepat, dan aman.';
        } elseif ($component === 'marketplace/products') {
            $title = 'Semua Produk UMKM — Mejakas Marketplace';
            $description = 'Jelajahi berbagai produk UMKM berkualitas dengan harga terbaik dan pembayaran QRIS instan di Mejakas.';
        }

        return [
            'title' => $title,
            'description' => $description,
            'canonical' => $canonical,
            'robots' => $robots,
            'og_type' => $ogType,
            'og_image' => $ogImage,
            'json_ld' => $jsonLd,
        ];
    }
}
