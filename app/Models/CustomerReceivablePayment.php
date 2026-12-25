<?php

namespace App\Models;

use App\Traits\HasTenant;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class CustomerReceivablePayment extends Model
{
    use HasFactory, HasTenant;

    protected $fillable = [
        'tenant_id',
        'receivable_id',
        'user_id',
        'shift_id',
        'amount',
        'payment_method',
        'notes',
        'paid_at',
    ];

    protected $casts = [
        'amount' => 'float',
        'paid_at' => 'datetime',
    ];

    public function receivable(): BelongsTo
    {
        return $this->belongsTo(CustomerReceivable::class, 'receivable_id');
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function shift(): BelongsTo
    {
        return $this->belongsTo(Shift::class);
    }
}
