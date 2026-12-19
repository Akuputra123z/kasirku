<?php

namespace App\Services;

use Illuminate\Support\Facades\Cache;

class TenantSyncService
{
    public const CHANNELS = ['transactions', 'catalog', 'shifts', 'store'];

    public function getState(int|string $tenantId): array
    {
        $state = Cache::get($this->cacheKey($tenantId));

        if (! is_array($state)) {
            return [
                'version' => 0,
                'transactions' => 0,
                'catalog' => 0,
                'shifts' => 0,
                'store' => 0,
                'updated_at' => null,
            ];
        }

        return [
            'version' => (int) ($state['version'] ?? 0),
            'transactions' => (int) ($state['transactions'] ?? 0),
            'catalog' => (int) ($state['catalog'] ?? 0),
            'shifts' => (int) ($state['shifts'] ?? 0),
            'store' => (int) ($state['store'] ?? 0),
            'updated_at' => $state['updated_at'] ?? null,
        ];
    }

    public function touch(int|string|null $tenantId, string $channel): void
    {
        if (! $tenantId) {
            return;
        }

        $state = $this->getState($tenantId);
        $next = max((int) round(microtime(true) * 1000), $state['version'] + 1);

        $state['version'] = $next;
        if (in_array($channel, self::CHANNELS, true)) {
            $state[$channel] = $next;
        }
        $state['updated_at'] = now()->toIso8601String();

        Cache::put($this->cacheKey($tenantId), $state, now()->addDays(7));
    }

    protected function cacheKey(int|string $tenantId): string
    {
        return "tenant:{$tenantId}:sync_state";
    }
}
