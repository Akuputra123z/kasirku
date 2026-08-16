<?php

namespace App\Models;

use App\Traits\HasTenant;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class FlashSaleItem extends Model
{
    use HasFactory, HasTenant;

    protected $fillable = [
        'tenant_id',
        'flash_sale_id',
        'product_id',
        'flash_price',
        'stock_limit',
        'sold_count',
        'max_per_customer',
    ];

    protected $casts = [
        'flash_price' => 'float',
        'stock_limit' => 'integer',
        'sold_count' => 'integer',
        'max_per_customer' => 'integer',
    ];

    public function flashSale(): BelongsTo
    {
        return $this->belongsTo(FlashSale::class);
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }

    public function purchases(): HasMany
    {
        return $this->hasMany(FlashSalePurchase::class);
    }

    public function getRemainingStockAttribute(): ?int
    {
        if ($this->stock_limit === null) {
            return null;
        }

        return max(0, $this->stock_limit - $this->sold_count);
    }

    /**
     * Catat pembelian flash sale secara atomik.
     *
     * Mengunci baris, memvalidasi kuota stok dan batas per pelanggan,
     * lalu meng-increment sold_count. Mengembalikan false jika kuota habis
     * atau melebihi max_per_customer.
     */
    public function purchase(Order $order, User $user, int $quantity): bool
    {
        if ($quantity < 1) {
            return false;
        }

        return $this->getConnection()->transaction(function () use ($order, $user, $quantity) {
            /** @var FlashSaleItem $item */
            $item = static::query()->whereKey($this->id)->lockForUpdate()->first();

            if (! $item || ! $item->flashSale->isRunning()) {
                return false;
            }

            if ($item->stock_limit !== null && $item->sold_count + $quantity > $item->stock_limit) {
                return false;
            }

            $alreadyPurchased = $item->purchases()
                ->where('user_id', $user->id)
                ->sum('quantity');

            if ($alreadyPurchased + $quantity > $item->max_per_customer) {
                return false;
            }

            $item->increment('sold_count', $quantity);

            $item->purchases()->create([
                'tenant_id' => $item->tenant_id,
                'order_id' => $order->id,
                'user_id' => $user->id,
                'quantity' => $quantity,
                'unit_price' => $item->flash_price,
            ]);

            return true;
        });
    }
}
