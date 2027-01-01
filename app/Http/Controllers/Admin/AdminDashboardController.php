<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\AuditLog;
use App\Models\Order;
use App\Models\Tenant;
use App\Models\Transaction;
use App\Services\SubscriptionService;
use App\Support\BusinessCategories;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Inertia\Inertia;
use Inertia\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

class AdminDashboardController extends Controller
{
    public function index(Request $request): Response
    {
        $days = in_array((int) $request->integer('range', 30), [7, 30, 90, 365], true)
            ? (int) $request->integer('range', 30)
            : 30;

        $payload = $this->buildDashboardData($days);

        return Inertia::render('admin/dashboard', [
            ...$payload,
            'range' => $days,
            'subscriptionEnabled' => app(SubscriptionService::class)->isEnabled(),
        ]);
    }

    public function export(Request $request): StreamedResponse
    {
        $days = in_array((int) $request->integer('range', 30), [7, 30, 90, 365], true)
            ? (int) $request->integer('range', 30)
            : 30;

        $data = $this->buildDashboardData($days);
        $filename = 'mejakas-admin-dashboard-'.$days.'d-'.now()->format('Ymd').'.csv';

        return response()->streamDownload(function () use ($data, $days) {
            $out = fopen('php://output', 'w');
            fputcsv($out, ['MejaKas Super Admin Dashboard Export', "Rentang {$days} Hari", now()->toDateTimeString()]);
            fputcsv($out, []);
            fputcsv($out, ['KPI', 'Nilai', 'Perubahan vs Periode Lalu (%)']);
            foreach ($data['kpis'] as $kpi) {
                fputcsv($out, [$kpi['label'], $kpi['value'], $kpi['delta'].'%']);
            }
            fputcsv($out, []);
            fputcsv($out, ['Bulan', 'POS Offline (Rp)', 'Online & PPOB (Rp)', 'Total GMV (Rp)', 'Jumlah Transaksi']);
            foreach ($data['monthlySeries'] as $row) {
                fputcsv($out, [$row['month'], $row['offline'], $row['online'], $row['total'], $row['orders']]);
            }
            fputcsv($out, []);
            fputcsv($out, ['Kategori Usaha', 'Total Toko', 'Toko Aktif', 'Toko Premium', 'Transaksi POS', 'Omzet POS (Rp)']);
            foreach ($data['businessCategoryStats'] as $row) {
                fputcsv($out, [$row['label'], $row['stores'], $row['activeStores'], $row['premiumStores'], $row['transactions'], $row['gmv']]);
            }
            fclose($out);
        }, $filename, [
            'Content-Type' => 'text/csv; charset=UTF-8',
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    private function buildDashboardData(int $days): array
    {
        return Cache::remember("admin:dashboard:v4:{$days}", 60, function () use ($days): array {
            $now = now();
            $currentStart = $now->copy()->subDays($days)->startOfDay();
            $prevStart = $currentStart->copy()->subDays($days);
            $prevEnd = $currentStart->copy();

            $driver = DB::connection()->getDriverName();
            $monthExpr = $driver === 'sqlite'
                ? "strftime('%Y-%m', created_at)"
                : "DATE_FORMAT(created_at, '%Y-%m')";
            $dayExpr = $driver === 'sqlite'
                ? "strftime('%Y-%m-%d', created_at)"
                : "DATE_FORMAT(created_at, '%Y-%m-%d')";

            // --- 1. Tenants & Conversion ---
            $totalTenants = Tenant::count();
            $activeTenants = Tenant::where('subscription_status', 'active')->count();
            $suspendedTenants = Tenant::where('subscription_status', 'suspended')->count();

            $newTenantsCurrent = Tenant::where('created_at', '>=', $currentStart)->count();
            $newTenantsPrev = Tenant::whereBetween('created_at', [$prevStart, $prevEnd])->count();
            $activeRate = $totalTenants > 0 ? round(($activeTenants / $totalTenants) * 100, 1) : 0.0;

            // --- 2. GMV (POS Offline + Online Marketplace + PPOB) ---
            $posCurrent = (float) Transaction::withoutGlobalScopes()
                ->whereNull('voided_at')
                ->where('created_at', '>=', $currentStart)
                ->sum('total_amount');
            $posPrev = (float) Transaction::withoutGlobalScopes()
                ->whereNull('voided_at')
                ->whereBetween('created_at', [$prevStart, $prevEnd])
                ->sum('total_amount');

            $ordersCurrent = (float) Order::where('payment_status', 'paid')
                ->where('created_at', '>=', $currentStart)
                ->sum('total');
            $ordersPrev = (float) Order::where('payment_status', 'paid')
                ->whereBetween('created_at', [$prevStart, $prevEnd])
                ->sum('total');

            $gmvCurrent = $posCurrent + $ordersCurrent;
            $gmvPrev = $posPrev + $ordersPrev;
            $gmvDelta = $this->calcDelta($gmvCurrent, $gmvPrev);

            // --- 3. Platform Profit (PPOB Platform Margin + Markup) ---
            $ppobPaidQuery = Order::where('type', 'ppob')->where('payment_status', 'paid');
            $totalPpobRevenue = (float) $ppobPaidQuery->clone()->sum('ppob_markup');
            $ppobThisMonth = (float) $ppobPaidQuery->clone()
                ->where('created_at', '>=', $now->copy()->startOfMonth())
                ->sum('ppob_markup');
            $ppobCount = $ppobPaidQuery->clone()->count();

            $profitCurrent = (float) $ppobPaidQuery->clone()
                ->where('created_at', '>=', $currentStart)
                ->selectRaw('COALESCE(SUM(COALESCE(ppob_platform_margin, 0) + COALESCE(ppob_markup, 0)), 0) as total')
                ->value('total');
            $profitPrev = (float) $ppobPaidQuery->clone()
                ->whereBetween('created_at', [$prevStart, $prevEnd])
                ->selectRaw('COALESCE(SUM(COALESCE(ppob_platform_margin, 0) + COALESCE(ppob_markup, 0)), 0) as total')
                ->value('total');
            $profitDelta = $this->calcDelta($profitCurrent, $profitPrev);

            // --- 4. Pending Orders & Refund Queue ---
            $pendingCurrent = Order::where(function ($q) {
                $q->whereIn('status', ['pending', 'processing'])
                    ->orWhere('payment_status', 'refund_pending');
            })->count();
            $pendingPrev = Order::whereBetween('created_at', [$prevStart, $prevEnd])
                ->where(function ($q) {
                    $q->whereIn('status', ['pending', 'processing'])
                        ->orWhere('payment_status', 'refund_pending');
                })
                ->count();
            $pendingDelta = $this->calcDelta($pendingCurrent, $pendingPrev);

            // --- 5. Mini Sparklines (6 bucket terakhir untuk 4 KPI) ---
            $sparklineStart = $now->copy()->subDays(5)->startOfDay();
            $posDaily = Transaction::withoutGlobalScopes()
                ->whereNull('voided_at')
                ->where('created_at', '>=', $sparklineStart)
                ->selectRaw("{$dayExpr} as d, SUM(total_amount) as total")
                ->groupBy('d')
                ->pluck('total', 'd');
            $orderDaily = Order::where('created_at', '>=', $sparklineStart)
                ->selectRaw("{$dayExpr} as d, SUM(CASE WHEN payment_status = 'paid' THEN total ELSE 0 END) as paid_total, SUM(CASE WHEN type = 'ppob' AND payment_status = 'paid' THEN COALESCE(ppob_platform_margin,0) + COALESCE(ppob_markup,0) ELSE 0 END) as profit_total, SUM(CASE WHEN status IN ('pending','processing') OR payment_status = 'refund_pending' THEN 1 ELSE 0 END) as pending_cnt")
                ->groupBy('d')
                ->get()
                ->keyBy('d');
            $tenantDaily = Tenant::where('created_at', '>=', $sparklineStart)
                ->selectRaw("{$dayExpr} as d, COUNT(*) as cnt")
                ->groupBy('d')
                ->pluck('cnt', 'd');

            $gmvSpark = [];
            $profitSpark = [];
            $pendingSpark = [];
            $tenantSpark = [];
            for ($i = 5; $i >= 0; $i--) {
                $dKey = $now->copy()->subDays($i)->format('Y-m-d');
                $oRow = $orderDaily->get($dKey);
                $gmvSpark[] = (float) ($posDaily[$dKey] ?? 0) + (float) ($oRow->paid_total ?? 0);
                $profitSpark[] = (float) ($oRow->profit_total ?? 0);
                $pendingSpark[] = (int) ($oRow->pending_cnt ?? 0);
                $tenantSpark[] = (int) ($tenantDaily[$dKey] ?? 0);
            }

            // --- 6. Monthly Series (10 Bulan Terakhir: Dot Matrix + Breakdown Line Chart) ---
            $tenMonthsStart = $now->copy()->subMonths(9)->startOfMonth();
            $posMonthly = Transaction::withoutGlobalScopes()
                ->whereNull('voided_at')
                ->where('created_at', '>=', $tenMonthsStart)
                ->selectRaw("{$monthExpr} as m, SUM(total_amount) as total, COUNT(*) as cnt")
                ->groupBy('m')
                ->get()
                ->keyBy('m');

            $onlineMonthly = Order::where('payment_status', 'paid')
                ->where('created_at', '>=', $tenMonthsStart)
                ->selectRaw("{$monthExpr} as m, SUM(total) as total, COUNT(*) as cnt")
                ->groupBy('m')
                ->get()
                ->keyBy('m');

            $monthlySeries = [];
            $tenMonthTotal = 0.0;
            $tenMonthOnlineTotal = 0.0;
            for ($i = 9; $i >= 0; $i--) {
                $dt = $now->copy()->subMonths($i)->startOfMonth();
                $mKey = $dt->format('Y-m');
                $offlineVal = (float) ($posMonthly->get($mKey)->total ?? 0);
                $onlineVal = (float) ($onlineMonthly->get($mKey)->total ?? 0);
                $ordersCnt = (int) ($posMonthly->get($mKey)->cnt ?? 0) + (int) ($onlineMonthly->get($mKey)->cnt ?? 0);
                $totalVal = $offlineVal + $onlineVal;

                $tenMonthTotal += $totalVal;
                $tenMonthOnlineTotal += $onlineVal;

                $monthlySeries[] = [
                    'monthKey' => $mKey,
                    'month' => $dt->translatedFormat('M'),
                    'fullMonth' => $dt->translatedFormat('M Y'),
                    'offline' => round($offlineVal),
                    'online' => round($onlineVal),
                    'total' => round($totalVal),
                    'orders' => $ordersCnt,
                ];
            }

            // --- 7. Top Stores, Top PPOB Services & Sales by Channel (Donut) ---
            $topStores = Transaction::withoutGlobalScopes()
                ->whereNull('voided_at')
                ->where('created_at', '>=', $currentStart)
                ->selectRaw('tenant_id, SUM(total_amount) as gmv, COUNT(*) as trx_count')
                ->groupBy('tenant_id')
                ->orderByDesc('gmv')
                ->limit(5)
                ->get();

            $storeNames = Tenant::whereIn('id', $topStores->pluck('tenant_id'))->pluck('name', 'id');
            $topStoresList = $topStores->map(fn ($row) => [
                'name' => $storeNames[$row->tenant_id] ?? 'Toko #'.$row->tenant_id,
                'units' => (int) $row->trx_count,
                'value' => round((float) $row->gmv),
            ])->values()->all();

            $topPpobServices = Order::where('type', 'ppob')
                ->where('payment_status', 'paid')
                ->where('created_at', '>=', $currentStart)
                ->selectRaw("COALESCE(NULLIF(ppob_category, ''), COALESCE(NULLIF(ppob_brand, ''), 'PPOB')) as label, COUNT(*) as cnt, SUM(total) as total")
                ->groupBy('label')
                ->orderByDesc('cnt')
                ->limit(5)
                ->get()
                ->map(fn ($row) => [
                    'name' => (string) $row->label,
                    'units' => (int) $row->cnt,
                    'value' => round((float) $row->total),
                ])
                ->values()
                ->all();

            $marketplaceCurrent = (float) Order::where('type', '!=', 'ppob')
                ->where('payment_status', 'paid')
                ->where('created_at', '>=', $currentStart)
                ->sum('total');
            $ppobGmvCurrent = (float) Order::where('type', 'ppob')
                ->where('payment_status', 'paid')
                ->where('created_at', '>=', $currentStart)
                ->sum('total');

            $categoryDistribution = [
                ['name' => 'Kasir POS', 'value' => round($posCurrent), 'color' => '#131A38'],
                ['name' => 'PPOB Digital', 'value' => round($ppobGmvCurrent), 'color' => '#3B5284'],
                ['name' => 'Marketplace', 'value' => round($marketplaceCurrent), 'color' => '#F4B942'],
            ];

            // --- 7B. Distribusi Toko & Omzet per 6 Kategori Usaha (2 query terindeks) ---
            $tenantByCategory = Tenant::query()
                ->selectRaw("COALESCE(NULLIF(business_category, ''), 'retail') as cat_key, COUNT(*) as stores, SUM(CASE WHEN subscription_status = 'active' THEN 1 ELSE 0 END) as active_stores, SUM(CASE WHEN subscription_tier = 'premium' THEN 1 ELSE 0 END) as premium_stores")
                ->groupBy('cat_key')
                ->get()
                ->keyBy('cat_key');

            $gmvByCategory = DB::table('transactions')
                ->join('tenants', 'tenants.id', '=', 'transactions.tenant_id')
                ->whereNull('transactions.voided_at')
                ->where('transactions.created_at', '>=', $currentStart)
                ->selectRaw("COALESCE(NULLIF(tenants.business_category, ''), 'retail') as cat_key, SUM(transactions.total_amount) as gmv, COUNT(*) as trx_count")
                ->groupBy('cat_key')
                ->get()
                ->keyBy('cat_key');

            $categoryPalette = [
                'fnb' => '#2563EB',
                'retail' => '#10B981',
                'ppob_counter' => '#F59E0B',
                'fashion' => '#EC4899',
                'service' => '#6366F1',
                'pharmacy_hardware' => '#0EA5A4',
            ];

            $businessCategoryStats = collect(BusinessCategories::all())
                ->map(function (array $meta, string $key) use ($tenantByCategory, $gmvByCategory, $totalTenants, $categoryPalette): array {
                    $tRow = $tenantByCategory->get($key);
                    $gRow = $gmvByCategory->get($key);
                    $stores = (int) ($tRow->stores ?? 0);

                    return [
                        'key' => $key,
                        'label' => $meta['label'],
                        'shortLabel' => $meta['short_label'],
                        'stores' => $stores,
                        'activeStores' => (int) ($tRow->active_stores ?? 0),
                        'premiumStores' => (int) ($tRow->premium_stores ?? 0),
                        'gmv' => round((float) ($gRow->gmv ?? 0)),
                        'transactions' => (int) ($gRow->trx_count ?? 0),
                        'sharePct' => $totalTenants > 0 ? round(($stores / $totalTenants) * 100, 1) : 0.0,
                        'color' => $categoryPalette[$key] ?? '#131A38',
                    ];
                })
                ->sortByDesc(fn (array $row) => [$row['gmv'], $row['stores']])
                ->values()
                ->all();

            // --- 8. Legacy props (tetap dikirim agar kompatibel penuh) ---
            $monthlyGrowth = Tenant::selectRaw("{$monthExpr} as month, COUNT(*) as count")
                ->where('created_at', '>=', $now->copy()->subMonths(12))
                ->groupBy('month')
                ->orderBy('month')
                ->get()
                ->map(fn ($row) => [
                    'month' => Carbon::parse($row->month.'-01')->translatedFormat('M Y'),
                    'count' => (int) $row->count,
                ]);

            $recentActivity = AuditLog::with('causer')
                ->latest()
                ->take(6)
                ->get()
                ->map(fn ($log) => [
                    'id' => $log->id,
                    'user' => $log->causer?->name ?? 'System',
                    'action' => $log->event ?? $log->description,
                    'description' => $log->description,
                    'subject' => class_basename($log->subject_type ?? ''),
                    'created_at' => $log->created_at->diffForHumans(),
                ]);

            $latestTenants = Tenant::latest()->take(5)->get()->map(fn ($t) => [
                'id' => $t->id,
                'name' => $t->name,
                'slug' => $t->slug,
                'status' => $t->subscription_status,
                'created_at' => $t->created_at->diffForHumans(),
            ]);

            return [
                'dateLabel' => $now->translatedFormat('l, d F Y'),
                'rangeLabel' => $currentStart->translatedFormat('d M Y').' - '.$now->translatedFormat('d M Y'),
                'stats' => [
                    'total' => $totalTenants,
                    'active' => $activeTenants,
                    'suspended' => $suspendedTenants,
                    'ppobRevenue' => $totalPpobRevenue,
                    'ppobThisMonth' => $ppobThisMonth,
                    'ppobCount' => $ppobCount,
                ],
                'kpis' => [
                    [
                        'key' => 'gmv',
                        'label' => 'Total GMV Platform',
                        'value' => round($gmvCurrent),
                        'format' => 'currency',
                        'delta' => $gmvDelta,
                        'sparkline' => $gmvSpark,
                    ],
                    [
                        'key' => 'profit',
                        'label' => 'Profit PPOB',
                        'value' => round($profitCurrent),
                        'format' => 'currency',
                        'delta' => $profitDelta,
                        'sparkline' => $profitSpark,
                    ],
                    [
                        'key' => 'pending',
                        'label' => 'Pesanan Pending',
                        'value' => $pendingCurrent,
                        'format' => 'count',
                        'delta' => $pendingDelta,
                        'sparkline' => $pendingSpark,
                    ],
                    [
                        'key' => 'active_rate',
                        'label' => 'Rasio Toko Aktif',
                        'value' => $activeRate,
                        'format' => 'percent',
                        'delta' => $this->calcDelta($newTenantsCurrent, $newTenantsPrev),
                        'sparkline' => $tenantSpark,
                    ],
                ],
                'monthlySeries' => $monthlySeries,
                'revenueSummary' => [
                    'tenMonthTotal' => round($tenMonthTotal),
                    'tenMonthOnlineTotal' => round($tenMonthOnlineTotal),
                    'gmvDelta' => $gmvDelta,
                    'onlineDelta' => $this->calcDelta($ordersCurrent, $ordersPrev),
                ],
                'topStores' => [
                    'total' => round($posCurrent),
                    'delta' => $this->calcDelta($posCurrent, $posPrev),
                    'items' => $topStoresList,
                ],
                'topPpob' => [
                    'total' => round($ppobGmvCurrent),
                    'delta' => $profitDelta,
                    'items' => $topPpobServices,
                ],
                'categoryDistribution' => $categoryDistribution,
                'businessCategoryStats' => $businessCategoryStats,
                'monthlyGrowth' => $monthlyGrowth,
                'recentActivity' => $recentActivity,
                'latestTenants' => $latestTenants,
            ];
        });
    }

    private function calcDelta(float $current, float $previous): float
    {
        if ($previous <= 0) {
            return $current > 0 ? 100.0 : 0.0;
        }

        return round((($current - $previous) / $previous) * 100, 1);
    }
}
