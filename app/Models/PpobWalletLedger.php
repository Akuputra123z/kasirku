<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class PpobWalletLedger extends Model
{
    protected $fillable = [
        'tenant_id',
        'user_id',
        'order_id',
        'type',
        'amount',
        'balance_before',
        'balance_after',
        'reference_code',
        'status',
        'payment_method',
        'midtrans_order_id',
        'midtrans_transaction_id',
        'payment_payload',
        'notes',
    ];

    protected $casts = [
        'amount' => 'float',
        'balance_before' => 'float',
        'balance_after' => 'float',
        'payment_payload' => 'array',
    ];

    public function tenant(): BelongsTo
    {
        return $this->belongsTo(Tenant::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }
}
