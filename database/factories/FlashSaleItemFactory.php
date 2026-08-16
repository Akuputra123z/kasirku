<?php

namespace Database\Factories;

use App\Models\FlashSale;
use App\Models\FlashSaleItem;
use App\Models\Product;
use Illuminate\Database\Eloquent\Factories\Factory;

class FlashSaleItemFactory extends Factory
{
    protected $model = FlashSaleItem::class;

    public function definition(): array
    {
        return [
            'flash_sale_id' => FlashSale::factory(),
            'product_id' => Product::factory(),
            'flash_price' => fake()->randomElement([10000, 12000, 15000, 18000, 20000]),
            'stock_limit' => fake()->numberBetween(10, 100),
            'sold_count' => 0,
            'max_per_customer' => 1,
        ];
    }
}
