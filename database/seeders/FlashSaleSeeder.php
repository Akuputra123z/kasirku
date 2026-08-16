<?php

namespace Database\Seeders;

use App\Models\FlashSale;
use App\Models\FlashSaleItem;
use App\Models\Product;
use Illuminate\Database\Seeder;

class FlashSaleSeeder extends Seeder
{
    public function run(): void
    {
        $tenantId = tenant()?->id;

        $flashSale = FlashSale::firstOrCreate(
            ['tenant_id' => $tenantId, 'name' => 'Flash Sale Tengah Malam'],
            [
                'description' => 'Promo spesial hanya 12 jam. Stok terbatas!',
                'starts_at' => now()->subHour(),
                'ends_at' => now()->addHours(11),
                'is_published' => true,
            ]
        );

        $products = Product::query()
            ->where('tenant_id', $tenantId)
            ->visibleOnline()
            ->whereNotNull('online_price')
            ->where('online_price', '>', 0)
            ->limit(5)
            ->get();

        foreach ($products as $product) {
            FlashSaleItem::firstOrCreate(
                ['flash_sale_id' => $flashSale->id, 'product_id' => $product->id],
                [
                    'tenant_id' => $tenantId,
                    'flash_price' => (int) round($product->online_price * 0.8),
                    'stock_limit' => max(10, $product->stock_online ?? 10),
                    'sold_count' => 0,
                    'max_per_customer' => 1,
                ]
            );
        }
    }
}
