<?php

namespace Database\Seeders;

use App\Models\Category;
use App\Models\Customer;
use App\Models\CustomerAddress;
use App\Models\MarketplaceCategory;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use Illuminate\Database\Seeder;
use Spatie\Permission\Models\Role;
use Spatie\Permission\PermissionRegistrar;

class DummyMarketplaceSeeder extends Seeder
{
    public function run(): void
    {
        if (MarketplaceCategory::count() === 0) {
            $this->call(MarketplaceCategorySeeder::class);
        }

        $stores = [
            [
                'slug' => 'kedai-kopi-nusantara',
                'name' => 'Kedai Kopi Nusantara',
                'owner_email' => 'owner@kopinusantara.test',
                'owner_name' => 'Raka Pratama',
                'phone' => '081234560001',
                'address' => 'Jl. Braga No. 45, Sumur Bandung',
                'city' => 'Bandung',
                'province' => 'Jawa Barat',
                'shipping_cost' => 0,
                'color_theme' => '#059669',
                'store_description' => 'Kopi single origin, minuman dingin siap saji, dan camilan UMKM khas Bandung. Gratis ongkir untuk uji coba pembayaran!',
                'marketplace_category_slug' => 'kuliner',
                'categories' => [
                    'Kopi & Minuman' => 'Minuman kopi susu, espresso, dan teh artisan.',
                    'Biji Kopi & Bubuk' => 'Roast bean dan kopi bubuk pilihan Nusantara.',
                    'Snack & Pastry' => 'Camilan pendamping kopi buatan harian.',
                ],
                'products' => [
                    [
                        'sku' => 'KKN-TEST-001',
                        'name' => 'Sample Sachet Kopi Tubruk (Tes Bayar)',
                        'category' => 'Biji Kopi & Bubuk',
                        'price' => 1000,
                        'cost_price' => 500,
                        'stock' => 100,
                        'weight' => 50,
                        'description' => 'Produk sample nominal Rp 1.000 (gratis ongkir) untuk uji coba pembayaran otomatis QRIS / VA.',
                        'image' => 'https://images.unsplash.com/photo-1514432324607-a09d9b4aefdd?w=600&q=80',
                    ],
                    [
                        'sku' => 'KKN-TEST-002',
                        'name' => 'Gula Aren Cair Mini 50ml (Tes Bayar)',
                        'category' => 'Kopi & Minuman',
                        'price' => 2000,
                        'cost_price' => 1000,
                        'stock' => 100,
                        'weight' => 80,
                        'description' => 'Gula aren asli organik kemasan mini, cocok untuk tes transaksi pembayaran otomatis.',
                        'image' => 'https://images.unsplash.com/photo-1509042239860-f550ce710b93?w=600&q=80',
                    ],
                    [
                        'sku' => 'KKN-DRK-001',
                        'name' => 'Es Kopi Susu Gula Aren 1 Liter',
                        'category' => 'Kopi & Minuman',
                        'price' => 65000,
                        'cost_price' => 35000,
                        'stock' => 40,
                        'weight' => 1100,
                        'description' => 'Perpaduan espresso house blend Arabika-Robusta, susu segar, dan gula aren murni.',
                        'image' => 'https://images.unsplash.com/photo-1461023058943-07fcbe16d735?w=600&q=80',
                        'variants' => [
                            ['name' => 'Normal Sugar', 'additional_price' => 0, 'stock' => 25, 'sku' => 'KKN-DRK-001-N'],
                            ['name' => 'Less Sugar', 'additional_price' => 0, 'stock' => 15, 'sku' => 'KKN-DRK-001-L'],
                            ['name' => 'Extra Espresso Shot', 'additional_price' => 10000, 'stock' => 15, 'sku' => 'KKN-DRK-001-E'],
                        ],
                    ],
                    [
                        'sku' => 'KKN-BEN-001',
                        'name' => 'Arabika Aceh Gayo Roast Bean 250gr',
                        'category' => 'Biji Kopi & Bubuk',
                        'price' => 85000,
                        'cost_price' => 52000,
                        'stock' => 35,
                        'weight' => 300,
                        'description' => 'Medium roast dengan aroma rempah, coklat, dan keasaman seimbang. Freshly roasted.',
                        'image' => 'https://images.unsplash.com/photo-1447933601403-0c6688de566e?w=600&q=80',
                        'variants' => [
                            ['name' => 'Whole Bean', 'additional_price' => 0, 'stock' => 20, 'sku' => 'KKN-BEN-001-WB'],
                            ['name' => 'Giling Halus (Espresso)', 'additional_price' => 0, 'stock' => 15, 'sku' => 'KKN-BEN-001-FN'],
                        ],
                    ],
                    [
                        'sku' => 'KKN-BEN-002',
                        'name' => 'Robusta Temanggung Bubuk 250gr',
                        'category' => 'Biji Kopi & Bubuk',
                        'price' => 45000,
                        'cost_price' => 26000,
                        'stock' => 50,
                        'weight' => 300,
                        'description' => 'Kopi robusta body tebal dengan notes dark chocolate, cocok untuk kopi tubruk dan Vietnam drip.',
                        'image' => 'https://images.unsplash.com/photo-1559056199-641a0ac8b55e?w=600&q=80',
                    ],
                    [
                        'sku' => 'KKN-SNK-001',
                        'name' => 'Croissant Butter Box isi 4',
                        'category' => 'Snack & Pastry',
                        'price' => 48000,
                        'cost_price' => 25000,
                        'stock' => 25,
                        'weight' => 400,
                        'description' => 'Croissant renyah berlapis menggunakan French butter, dipanggang fresh setiap pagi.',
                        'image' => 'https://images.unsplash.com/photo-1555507036-ab1f4038808a?w=600&q=80',
                    ],
                ],
            ],
            [
                'slug' => 'batik-craft-jogja',
                'name' => 'Batik & Craft Jogja',
                'owner_email' => 'owner@batikjogja.test',
                'owner_name' => 'Siti Lestari',
                'phone' => '081234560002',
                'address' => 'Jl. Malioboro No. 88, Gedongtengen',
                'city' => 'Yogyakarta',
                'province' => 'DI Yogyakarta',
                'shipping_cost' => 15000,
                'color_theme' => '#b45309',
                'store_description' => 'Koleksi batik tulis, batik cap modern, dan kerajinan tangan asli pengrajin Yogyakarta.',
                'marketplace_category_slug' => 'fashion',
                'categories' => [
                    'Kemeja Batik Pria' => 'Kemeja batik katun primisima lengan pendek dan panjang.',
                    'Blouse & Outer Wanita' => 'Outer dan blouse batik kasual hingga formal.',
                    'Tas & Aksesori Etnik' => 'Tas kanvas tenun dan dompet batik.',
                ],
                'products' => [
                    [
                        'sku' => 'BCJ-KMJ-001',
                        'name' => 'Kemeja Batik Parang Modern Slimfit',
                        'category' => 'Kemeja Batik Pria',
                        'price' => 165000,
                        'cost_price' => 95000,
                        'stock' => 30,
                        'weight' => 350,
                        'description' => 'Katun primisima adem berlapis furing halus, motif Parang kontemporer untuk kerja & acara formal.',
                        'image' => 'https://images.unsplash.com/photo-1596755094514-f87e34085b2c?w=600&q=80',
                        'variants' => [
                            ['name' => 'Ukuran M', 'additional_price' => 0, 'stock' => 10, 'sku' => 'BCJ-KMJ-001-M'],
                            ['name' => 'Ukuran L', 'additional_price' => 0, 'stock' => 10, 'sku' => 'BCJ-KMJ-001-L'],
                            ['name' => 'Ukuran XL', 'additional_price' => 10000, 'stock' => 10, 'sku' => 'BCJ-KMJ-001-XL'],
                        ],
                    ],
                    [
                        'sku' => 'BCJ-KMJ-002',
                        'name' => 'Kemeja Batik Kawung Lengan Pendek',
                        'category' => 'Kemeja Batik Pria',
                        'price' => 135000,
                        'cost_price' => 78000,
                        'stock' => 28,
                        'weight' => 300,
                        'description' => 'Motif Kawung klasik warna sogan elegan, nyaman dipakai seharian.',
                        'image' => 'https://images.unsplash.com/photo-1602810318383-e386cc2a3ccf?w=600&q=80',
                    ],
                    [
                        'sku' => 'BCJ-WNT-001',
                        'name' => 'Outer Kimono Batik Cap Mega Mendung',
                        'category' => 'Blouse & Outer Wanita',
                        'price' => 149000,
                        'cost_price' => 85000,
                        'stock' => 22,
                        'weight' => 320,
                        'description' => 'Outer all-size bahan rayon viscose jatuh dan sejuk, cocok dipadukan dengan inner polos.',
                        'image' => 'https://images.unsplash.com/photo-1434389677669-e08b4cac3105?w=600&q=80',
                    ],
                    [
                        'sku' => 'BCJ-TAS-001',
                        'name' => 'Tote Bag Kanvas Kombinasi Tenun Ikat',
                        'category' => 'Tas & Aksesori Etnik',
                        'price' => 89000,
                        'cost_price' => 48000,
                        'stock' => 45,
                        'weight' => 400,
                        'description' => 'Tote bag muat laptop 14 inci dengan resleting utama dan kantong dalam.',
                        'image' => 'https://images.unsplash.com/photo-1548036328-c9fa89d128fa?w=600&q=80',
                    ],
                    [
                        'sku' => 'BCJ-TAS-002',
                        'name' => 'Dompet Clutch Batik Kulit Sintetis',
                        'category' => 'Tas & Aksesori Etnik',
                        'price' => 55000,
                        'cost_price' => 28000,
                        'stock' => 60,
                        'weight' => 200,
                        'description' => 'Clutch ringkas dengan aksen batik tulis dan tali pergelangan.',
                        'image' => 'https://images.unsplash.com/photo-1590874103328-eac38a683ce7?w=600&q=80',
                    ],
                ],
            ],
            [
                'slug' => 'techzone-aksesoris',
                'name' => 'TechZone Aksesoris',
                'owner_email' => 'owner@techzone.test',
                'owner_name' => 'Dimas Wijaya',
                'phone' => '081234560003',
                'address' => 'Jl. Fatmawati Raya No. 19, Cilandak',
                'city' => 'Jakarta Selatan',
                'province' => 'DKI Jakarta',
                'shipping_cost' => 12000,
                'color_theme' => '#2563eb',
                'store_description' => 'Aksesoris laptop, gadget, keyboard mechanical, dan perlengkapan kerja WFH bergaransi resmi.',
                'marketplace_category_slug' => 'elektronik',
                'categories' => [
                    'Keyboard & Mouse' => 'Peripheral kerja dan gaming wireless maupun kabel.',
                    'Audio & Headset' => 'TWS, headphone, dan mikrofon kondensor.',
                    'Charger & Kabel' => 'Adaptor GaN fast charging dan kabel USB-C.',
                ],
                'products' => [
                    [
                        'sku' => 'TZ-KB-001',
                        'name' => 'Keyboard Mechanical 75% Wireless Hot-Swap',
                        'category' => 'Keyboard & Mouse',
                        'price' => 425000,
                        'cost_price' => 290000,
                        'stock' => 18,
                        'weight' => 850,
                        'description' => 'Tri-mode (Bluetooth 5.0, 2.4GHz, USB-C), keycaps PBT double-shot, baterai 3000mAh.',
                        'image' => 'https://images.unsplash.com/photo-1587829741301-dc798b83add3?w=600&q=80',
                        'variants' => [
                            ['name' => 'Brown Switch (Tactile)', 'additional_price' => 0, 'stock' => 10, 'sku' => 'TZ-KB-001-BR'],
                            ['name' => 'Red Switch (Linear)', 'additional_price' => 0, 'stock' => 8, 'sku' => 'TZ-KB-001-RD'],
                        ],
                    ],
                    [
                        'sku' => 'TZ-MS-001',
                        'name' => 'Mouse Wireless Silent Click Ergonomis',
                        'category' => 'Keyboard & Mouse',
                        'price' => 115000,
                        'cost_price' => 65000,
                        'stock' => 50,
                        'weight' => 180,
                        'description' => 'DPI dapat diatur hingga 2400, klik senyap, cocok untuk kantor dan kafe.',
                        'image' => 'https://images.unsplash.com/photo-1527864550417-7fd91fc51a46?w=600&q=80',
                    ],
                    [
                        'sku' => 'TZ-AU-001',
                        'name' => 'Earbuds TWS Active Noise Cancelling',
                        'category' => 'Audio & Headset',
                        'price' => 249000,
                        'cost_price' => 150000,
                        'stock' => 30,
                        'weight' => 150,
                        'description' => 'ANC hingga 35dB, total playtime 28 jam dengan charging case USB-C.',
                        'image' => 'https://images.unsplash.com/photo-1590658268037-6bf12165a8df?w=600&q=80',
                    ],
                    [
                        'sku' => 'TZ-CH-001',
                        'name' => 'Charger GaN 65W 3-Port Fast Charging',
                        'category' => 'Charger & Kabel',
                        'price' => 189000,
                        'cost_price' => 115000,
                        'stock' => 40,
                        'weight' => 220,
                        'description' => '2x USB-C PD + 1x USB-A QC 3.0, bisa mengisi daya laptop dan smartphone sekaligus.',
                        'image' => 'https://images.unsplash.com/photo-1583863788434-e58a36330cf0?w=600&q=80',
                    ],
                    [
                        'sku' => 'TZ-CH-002',
                        'name' => 'Kabel USB-C to USB-C 100W Braided 2 Meter',
                        'category' => 'Charger & Kabel',
                        'price' => 49000,
                        'cost_price' => 22000,
                        'stock' => 80,
                        'weight' => 100,
                        'description' => 'Nylon braided tahan tekuk dengan chip E-Marker untuk pengisian daya cepat dan aman.',
                        'image' => 'https://images.unsplash.com/photo-1615526675159-e248c3021d3f?w=600&q=80',
                    ],
                ],
            ],
            [
                'slug' => 'dapur-home-living',
                'name' => 'Dapur & Home Living',
                'owner_email' => 'owner@dapurhome.test',
                'owner_name' => 'Nadia Kusuma',
                'phone' => '081234560004',
                'address' => 'Jl. Darmo Permai No. 12, Sukomanunggal',
                'city' => 'Surabaya',
                'province' => 'Jawa Timur',
                'shipping_cost' => 10000,
                'color_theme' => '#0d9488',
                'store_description' => 'Perlengkapan dapur estetik, botol minum vacuum, dan dekorasi rumah minimalis.',
                'marketplace_category_slug' => 'rumah-tangga',
                'categories' => [
                    'Peralatan Dapur' => 'Wajan anti lengket, pisau, dan alat masak harian.',
                    'Botol & Tumbler' => 'Tumbler tahan panas dingin stainless steel.',
                    'Dekorasi & Aroma' => 'Lilin aromaterapi dan reed diffuser ruangan.',
                ],
                'products' => [
                    [
                        'sku' => 'DHL-TM-001',
                        'name' => 'Tumbler Vacuum Stainless 500ml Matte',
                        'category' => 'Botol & Tumbler',
                        'price' => 79000,
                        'cost_price' => 42000,
                        'stock' => 55,
                        'weight' => 350,
                        'description' => 'Menjaga minuman dingin hingga 12 jam dan panas hingga 8 jam. Bahan SUS304 food grade.',
                        'image' => 'https://images.unsplash.com/photo-1602143407151-7111542de6e8?w=600&q=80',
                        'variants' => [
                            ['name' => 'Hitam Matte', 'additional_price' => 0, 'stock' => 20, 'sku' => 'DHL-TM-001-BK'],
                            ['name' => 'Sage Green', 'additional_price' => 0, 'stock' => 20, 'sku' => 'DHL-TM-001-SG'],
                            ['name' => 'Cream', 'additional_price' => 0, 'stock' => 15, 'sku' => 'DHL-TM-001-CR'],
                        ],
                    ],
                    [
                        'sku' => 'DHL-DP-001',
                        'name' => 'Wajan Granite Anti Lengket 24cm',
                        'category' => 'Peralatan Dapur',
                        'price' => 159000,
                        'cost_price' => 95000,
                        'stock' => 25,
                        'weight' => 1200,
                        'description' => 'PFOA free, kompatibel kompor gas dan induksi, gagang kayu ergonomis anti panas.',
                        'image' => 'https://images.unsplash.com/photo-1584990347449-a424d5b65460?w=600&q=80',
                    ],
                    [
                        'sku' => 'DHL-DP-002',
                        'name' => 'Set Spatula Silikon Food Grade (5 Pcs)',
                        'category' => 'Peralatan Dapur',
                        'price' => 68000,
                        'cost_price' => 35000,
                        'stock' => 40,
                        'weight' => 450,
                        'description' => 'Tahan panas hingga 230°C, tidak menggores wajan anti lengket.',
                        'image' => 'https://images.unsplash.com/photo-1556909114-f6e7ad7d3136?w=600&q=80',
                    ],
                    [
                        'sku' => 'DHL-DK-001',
                        'name' => 'Reed Diffuser Lavender & Chamomile 100ml',
                        'category' => 'Dekorasi & Aroma',
                        'price' => 59000,
                        'cost_price' => 28000,
                        'stock' => 45,
                        'weight' => 300,
                        'description' => 'Pengharum ruangan tahan hingga 45 hari lengkap dengan 5 fiber stick.',
                        'image' => 'https://images.unsplash.com/photo-1602607203588-d6e62a006564?w=600&q=80',
                    ],
                    [
                        'sku' => 'DHL-DK-002',
                        'name' => 'Lilin Aromaterapi Soy Wax Vanilla Coffee',
                        'category' => 'Dekorasi & Aroma',
                        'price' => 45000,
                        'cost_price' => 20000,
                        'stock' => 50,
                        'weight' => 280,
                        'description' => '100% soy wax ramah lingkungan, waktu bakar hingga 30 jam.',
                        'image' => 'https://images.unsplash.com/photo-1603006905003-be475563bc59?w=600&q=80',
                    ],
                ],
            ],
        ];

        $totalStores = 0;
        $totalProducts = 0;

        foreach ($stores as $storeData) {
            $tenant = Tenant::updateOrCreate(
                ['slug' => $storeData['slug']],
                [
                    'name' => $storeData['name'],
                    'address' => $storeData['address'],
                    'phone' => $storeData['phone'],
                    'city' => $storeData['city'],
                    'province' => $storeData['province'],
                    'shipping_cost' => $storeData['shipping_cost'],
                    'color_theme' => $storeData['color_theme'],
                    'store_description' => $storeData['store_description'],
                    'subscription_status' => 'active',
                    'subscription_tier' => 'premium',
                    'subscription_expires_at' => now()->addYear(),
                ],
            );
            $totalStores++;

            app()->instance('current.tenant', $tenant);
            config()->set('permission.cache.key', 'spatie.permission.cache.'.$tenant->id);
            app(PermissionRegistrar::class)->forgetCachedPermissions();

            (new RoleAndPermissionSeeder)->run($tenant->id);
            (new PaymentMethodSeeder)->run();

            $owner = User::firstOrCreate(
                ['email' => $storeData['owner_email']],
                [
                    'name' => $storeData['owner_name'],
                    'password' => bcrypt('password'),
                    'email_verified_at' => now(),
                ],
            );

            $adminRole = Role::where('name', 'admin')
                ->where('tenant_id', $tenant->id)
                ->first();
            if ($adminRole && ! $owner->hasRole($adminRole)) {
                $owner->assignRole($adminRole);
            }

            TenantUser::firstOrCreate(
                ['user_id' => $owner->id, 'tenant_id' => $tenant->id],
                ['role' => 'owner', 'is_active' => true],
            );

            $marketplaceCatId = MarketplaceCategory::where('slug', $storeData['marketplace_category_slug'])->value('id');

            $categoryMap = [];
            foreach ($storeData['categories'] as $catName => $catDesc) {
                $category = Category::updateOrCreate(
                    ['tenant_id' => $tenant->id, 'name' => $catName],
                    [
                        'description' => $catDesc,
                        'marketplace_category_id' => $marketplaceCatId,
                    ],
                );
                $categoryMap[$catName] = $category->id;
            }

            foreach ($storeData['products'] as $productData) {
                $product = Product::updateOrCreate(
                    ['tenant_id' => $tenant->id, 'sku' => $productData['sku']],
                    [
                        'name' => $productData['name'],
                        'description' => $productData['description'],
                        'price' => $productData['price'],
                        'cost_price' => $productData['cost_price'],
                        'stock' => $productData['stock'],
                        'stock_online' => $productData['stock'],
                        'weight' => $productData['weight'],
                        'category_id' => $categoryMap[$productData['category']] ?? null,
                        'image' => $productData['image'],
                        'status' => 'active',
                        'visible_online' => true,
                    ],
                );
                $totalProducts++;

                foreach ($productData['variants'] ?? [] as $variantData) {
                    ProductVariant::updateOrCreate(
                        ['tenant_id' => $tenant->id, 'product_id' => $product->id, 'name' => $variantData['name']],
                        [
                            'sku' => $variantData['sku'],
                            'additional_price' => $variantData['additional_price'],
                            'stock' => $variantData['stock'],
                            'weight' => $productData['weight'],
                        ],
                    );
                }
            }
        }

        if (app()->bound('current.tenant')) {
            app()->forgetInstance('current.tenant');
        }
        config()->set('permission.cache.key', 'spatie.permission.cache');

        // Akun pembeli dummy agar bisa langsung tes checkout di marketplace
        $buyerUser = User::firstOrCreate(
            ['email' => 'pembeli@demo.com'],
            [
                'name' => 'Pembeli Demo',
                'password' => bcrypt('password'),
                'email_verified_at' => now(),
            ],
        );

        $customer = Customer::firstOrCreate(
            ['user_id' => $buyerUser->id],
            [
                'name' => 'Pembeli Demo',
                'email' => 'pembeli@demo.com',
                'phone' => '081234567890',
            ],
        );

        CustomerAddress::firstOrCreate(
            ['customer_id' => $customer->id, 'recipient_name' => 'Pembeli Demo'],
            [
                'phone' => '081234567890',
                'address' => 'Jl. Sudirman Kav. 10, Karet Tengsin',
                'city' => 'Jakarta Pusat',
                'province' => 'DKI Jakarta',
                'postal_code' => '10220',
                'is_default' => true,
            ],
        );

        $this->command?->info("Berhasil membuat {$totalStores} toko dummy, {$totalProducts} produk dummy, dan 1 akun pembeli demo (pembeli@demo.com / password).");
    }
}
