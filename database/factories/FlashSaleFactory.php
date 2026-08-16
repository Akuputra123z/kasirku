<?php

namespace Database\Factories;

use App\Models\FlashSale;
use Illuminate\Database\Eloquent\Factories\Factory;

class FlashSaleFactory extends Factory
{
    protected $model = FlashSale::class;

    public function definition(): array
    {
        return [
            'name' => fake()->unique()->randomElement([
                'Flash Sale Tengah Malam',
                'Flash Sale Weekend',
                'Flash Sale Payday',
                'Flash Sale Spesial',
            ]),
            'description' => fake()->sentence(),
            'banner' => null,
            'starts_at' => now()->subHour(),
            'ends_at' => now()->addHours(11),
            'is_published' => true,
        ];
    }

    public function upcoming(): static
    {
        return $this->state(fn () => [
            'starts_at' => now()->addDay(),
            'ends_at' => now()->addDays(2),
        ]);
    }

    public function ended(): static
    {
        return $this->state(fn () => [
            'starts_at' => now()->subDays(2),
            'ends_at' => now()->subDay(),
        ]);
    }

    public function unpublished(): static
    {
        return $this->state(fn () => [
            'is_published' => false,
        ]);
    }
}
