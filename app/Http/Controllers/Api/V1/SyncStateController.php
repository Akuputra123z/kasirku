<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\TenantSyncService;
use Illuminate\Http\JsonResponse;

class SyncStateController extends Controller
{
    public function __invoke(TenantSyncService $syncService): JsonResponse
    {
        $tenant = app('current.tenant');

        return response()->json([
            'tenant_id' => $tenant->id,
            ...$syncService->getState($tenant->id),
        ]);
    }
}
