<?php

declare(strict_types=1);

namespace App\Http\Controllers\Tenant;

use App\Http\Controllers\Controller;
use App\Models\TenantUser;
use App\Services\PpobWalletService;
use Illuminate\Http\Request;
use Inertia\Inertia;
use Inertia\Response;

class PpobPageController extends Controller
{
    public function __construct(
        private PpobWalletService $wallet,
    ) {}

    public function index(Request $request): Response
    {
        $tenant = tenant();
        $tenant?->refresh();

        $cfg = is_array($tenant?->settings['digiflazz'] ?? null)
            ? $tenant->settings['digiflazz']
            : [];

        $canManage = $tenant !== null && (
            $request->user()->hasRole('super-admin')
            || TenantUser::where('user_id', $request->user()->id)
                ->where('tenant_id', $tenant->id)
                ->whereIn('role', ['owner', 'admin'])
                ->exists()
        );

        return Inertia::render('tenant/ppob/index', [
            'initialWallet' => [
                'wallet_balance' => (float) ($tenant?->ppob_balance ?? 0),
                'markup_amount' => (int) ($cfg['markup_amount'] ?? 1500),
                'round_step' => (int) ($cfg['round_step'] ?? 500),
                'platform_margin' => $this->wallet->platformMarginForTenant($tenant),
                'can_manage' => $canManage,
            ],
        ]);
    }
}
