<?php

namespace App\Models;

use App\Traits\HasTenant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class AiUsageLog extends Model
{
    use HasTenant;

    public $timestamps = false;

    protected $fillable = [
        'tenant_id',
        'user_id',
        'feature',
        'model',
        'matched_items',
        'prompt_tokens',
        'output_tokens',
        'latency_ms',
        'status',
        'created_at',
    ];

    protected $casts = [
        'matched_items' => 'integer',
        'prompt_tokens' => 'integer',
        'output_tokens' => 'integer',
        'latency_ms' => 'integer',
        'created_at' => 'datetime',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
