<?php

namespace App\Support;

use App\Models\Category;
use App\Models\Tenant;

final class BusinessCategories
{
    public const DEFAULT = 'retail';

    /**
     * Daftar 6 kategori usaha resmi MejaKas beserta preset kategori produk awal.
     *
     * @return array<string, array{
     *     key: string,
     *     label: string,
     *     short_label: string,
     *     description: string,
     *     default_categories: list<string>
     * }>
     */
    public static function all(): array
    {
        return [
            'fnb' => [
                'key' => 'fnb',
                'label' => 'Kuliner / F&B',
                'short_label' => 'Kuliner & F&B',
                'description' => 'Coffee shop, rumah makan, bakery, minuman & restoran',
                'default_categories' => ['Makanan', 'Minuman', 'Camilan', 'Paket Hemat'],
            ],
            'retail' => [
                'key' => 'retail',
                'label' => 'Ritel & Toko Kelontong',
                'short_label' => 'Ritel & Kelontong',
                'description' => 'Minimarket, warung sembako, frozen food & ATK',
                'default_categories' => ['Sembako', 'Minuman Kemasan', 'Makanan Ringan', 'Kebutuhan Rumah'],
            ],
            'ppob_counter' => [
                'key' => 'ppob_counter',
                'label' => 'Konter HP, Aksesoris & Agen PPOB',
                'short_label' => 'Konter HP & PPOB',
                'description' => 'Pulsa, kuota, token PLN, aksesoris & servis HP',
                'default_categories' => ['Aksesoris HP', 'Kartu Perdana', 'Voucher Data', 'Servis & Sparepart'],
            ],
            'fashion' => [
                'key' => 'fashion',
                'label' => 'Fashion, Kosmetik & Skincare',
                'short_label' => 'Fashion & Kosmetik',
                'description' => 'Baju, hijab, sepatu, skincare & parfum',
                'default_categories' => ['Atasan & Baju', 'Hijab & Aksesoris', 'Skincare', 'Kosmetik & Parfum'],
            ],
            'service' => [
                'key' => 'service',
                'label' => 'Jasa & Layanan Harian',
                'short_label' => 'Jasa & Layanan',
                'description' => 'Laundry, barbershop, salon, bengkel & cuci motor',
                'default_categories' => ['Layanan Utama', 'Paket Layanan', 'Tambahan', 'Produk Pendukung'],
            ],
            'pharmacy_hardware' => [
                'key' => 'pharmacy_hardware',
                'label' => 'Apotek, Toko Obat & Bangunan / Pertanian',
                'short_label' => 'Apotek & Bangunan',
                'description' => 'Apotek rakyat, herbal, bahan bangunan & pertanian',
                'default_categories' => ['Obat & Vitamin', 'Alat Kesehatan', 'Bahan Bangunan', 'Alat & Pertanian'],
            ],
        ];
    }

    /**
     * @return list<string>
     */
    public static function keys(): array
    {
        return array_keys(self::all());
    }

    public static function normalize(?string $key): string
    {
        $clean = strtolower(trim((string) $key));

        return array_key_exists($clean, self::all()) ? $clean : self::DEFAULT;
    }

    /**
     * Membuat kategori produk awal secara otomatis saat toko baru mendaftar
     * agar kasir tidak melihat layar katalog kosong.
     */
    public static function seedDefaultCategories(Tenant $tenant): void
    {
        if (Category::where('tenant_id', $tenant->id)->exists()) {
            return;
        }

        $categoryKey = self::normalize($tenant->business_category);
        $presets = self::all()[$categoryKey]['default_categories'] ?? [];

        foreach ($presets as $name) {
            Category::create([
                'tenant_id' => $tenant->id,
                'name' => $name,
                'description' => null,
            ]);
        }
    }
}
