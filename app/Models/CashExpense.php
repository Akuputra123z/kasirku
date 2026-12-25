<?php

namespace App\Models;

use App\Traits\HasTenant;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class CashExpense extends Model
{
    use HasFactory, HasTenant;

    public const CATEGORIES = [
        'Operasional',
        'Belanja Bahan',
        'Listrik & Air',
        'Gaji',
        'Sewa',
        'Lainnya',
    ];

    protected $fillable = [
        'tenant_id',
        'shift_id',
        'user_id',
        'category',
        'amount',
        'notes',
        'expense_date',
    ];

    protected $casts = [
        'amount' => 'float',
        'expense_date' => 'datetime',
    ];

    public function shift(): BelongsTo
    {
        return $this->belongsTo(Shift::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
