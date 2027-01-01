<?php

namespace App\Services;

use App\Models\Tenant;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Query\Builder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

class TenantAnalyticsService
{
    public const SUMMARY_CACHE_KEY = 'admin:tenant-analytics:summary:v1';

    public const VALID_SEGMENTS = [
        'all',
        'stuck_zero_products',
        'no_transactions',
        'expiring_soon',
        'active_pos',
        'ppob_active',
        'paid_pro',
    ];

    public const VALID_SORTS = [
        'newest',
        'gmv_desc',
        'trx_desc',
        'products_desc',
        'last_active',
    ];

    /**
     * Ambil ringkasan funnel aktivasi, KPI pendapatan, dan jumlah per segmen.
     * Di-cache 60 detik agar beban query database tetap minimal.
     *
     * @return array<string, mixed>
     */
    public function getSummary(bool $forceRefresh = false): array
    {
        if ($forceRefresh) {
            Cache::forget(self::SUMMARY_CACHE_KEY);
        }

        return Cache::remember(self::SUMMARY_CACHE_KEY, 60, function (): array {
            $now = now();
            $sevenDaysFromNow = $now->copy()->addDays(7);
            $thirtyDaysAgo = $now->copy()->subDays(30);

            $totalTenants = (int) DB::table('tenants')->count();
            $recent30dSignups = (int) DB::table('tenants')
                ->where('created_at', '>=', $thirtyDaysAgo)
                ->count();

            $withProducts = (int) DB::table('products')
                ->whereNull('deleted_at')
                ->distinct('tenant_id')
                ->count('tenant_id');

            $withPosTrx = (int) DB::table('transactions')
                ->distinct('tenant_id')
                ->count('tenant_id');

            $withKasbon = (int) DB::table('customer_receivables')
                ->distinct('tenant_id')
                ->count('tenant_id');

            $withPpob = (int) DB::table('orders')
                ->whereNotNull('digiflazz_ref_id')
                ->distinct('tenant_id')
                ->count('tenant_id');

            $withKasbonOrPpob = (int) DB::table('tenants')
                ->where(function (Builder $q): void {
                    $q->whereExists(function (Builder $sub): void {
                        $sub->selectRaw('1')
                            ->from('customer_receivables')
                            ->whereColumn('customer_receivables.tenant_id', 'tenants.id');
                    })->orWhereExists(function (Builder $sub): void {
                        $sub->selectRaw('1')
                            ->from('orders')
                            ->whereColumn('orders.tenant_id', 'tenants.id')
                            ->whereNotNull('orders.digiflazz_ref_id');
                    });
                })
                ->count();

            $paidProCount = (int) DB::table('tenants')
                ->whereIn('subscription_tier', ['pro', 'premium'])
                ->where(function (Builder $q) use ($now): void {
                    $q->whereNull('subscription_expires_at')
                        ->orWhere('subscription_expires_at', '>', $now);
                })
                ->count();

            $expiringSoonCount = (int) DB::table('tenants')
                ->whereNotNull('subscription_expires_at')
                ->whereBetween('subscription_expires_at', [$now, $sevenDaysFromNow])
                ->count();

            $stuckZeroProducts = max(0, $totalTenants - $withProducts);
            $hasProductsNoTrx = (int) DB::table('tenants')
                ->whereExists(function (Builder $sub): void {
                    $sub->selectRaw('1')
                        ->from('products')
                        ->whereColumn('products.tenant_id', 'tenants.id')
                        ->whereNull('products.deleted_at');
                })
                ->whereNotExists(function (Builder $sub): void {
                    $sub->selectRaw('1')
                        ->from('transactions')
                        ->whereColumn('transactions.tenant_id', 'tenants.id');
                })
                ->count();

            $posStats = DB::table('transactions')
                ->selectRaw('COUNT(*) as total_trx, COALESCE(SUM(total_amount), 0) as total_gmv')
                ->first();

            $ppobPlatformRevenue = (float) DB::table('orders')
                ->whereNotNull('digiflazz_ref_id')
                ->where('payment_status', 'paid')
                ->sum('ppob_platform_margin');

            $subscriptionRevenue30d = (float) DB::table('subscriptions')
                ->where('status', 'paid')
                ->where('created_at', '>=', $thirtyDaysAgo)
                ->sum('amount');

            $pct = static fn (int $count): float => $totalTenants > 0
                ? round(($count / $totalTenants) * 100, 1)
                : 0.0;

            return [
                'kpis' => [
                    'total_tenants' => $totalTenants,
                    'recent_30d_signups' => $recent30dSignups,
                    'activation_product_rate' => $pct($withProducts),
                    'activation_trx_rate' => $pct($withPosTrx),
                    'paid_pro_count' => $paidProCount,
                    'paid_conversion_rate' => $pct($paidProCount),
                    'stuck_zero_products' => $stuckZeroProducts,
                    'expiring_soon' => $expiringSoonCount,
                    'total_pos_trx' => (int) ($posStats->total_trx ?? 0),
                    'total_pos_gmv' => (float) ($posStats->total_gmv ?? 0),
                    'ppob_platform_revenue' => $ppobPlatformRevenue,
                    'subscription_revenue_30d' => $subscriptionRevenue30d,
                ],
                'funnel' => [
                    [
                        'key' => 'registered',
                        'label' => 'Daftar Toko',
                        'count' => $totalTenants,
                        'rate' => 100.0,
                        'segment' => 'all',
                    ],
                    [
                        'key' => 'has_products',
                        'label' => 'Input ≥1 Produk',
                        'count' => $withProducts,
                        'rate' => $pct($withProducts),
                        'segment' => 'no_transactions',
                    ],
                    [
                        'key' => 'has_pos_trx',
                        'label' => 'Transaksi Kasir',
                        'count' => $withPosTrx,
                        'rate' => $pct($withPosTrx),
                        'segment' => 'active_pos',
                    ],
                    [
                        'key' => 'has_retention_feature',
                        'label' => 'Pakai Kasbon / PPOB',
                        'count' => $withKasbonOrPpob,
                        'rate' => $pct($withKasbonOrPpob),
                        'segment' => 'ppob_active',
                    ],
                    [
                        'key' => 'paid_pro',
                        'label' => 'Langganan Pro',
                        'count' => $paidProCount,
                        'rate' => $pct($paidProCount),
                        'segment' => 'paid_pro',
                    ],
                ],
                'segment_counts' => [
                    'all' => $totalTenants,
                    'stuck_zero_products' => $stuckZeroProducts,
                    'no_transactions' => $hasProductsNoTrx,
                    'expiring_soon' => $expiringSoonCount,
                    'active_pos' => $withPosTrx,
                    'ppob_active' => $withPpob,
                    'paid_pro' => $paidProCount,
                ],
                'feature_adoption' => [
                    'kasbon_tenants' => $withKasbon,
                    'ppob_tenants' => $withPpob,
                ],
                'generated_at' => $now->toIso8601String(),
            ];
        });
    }

    /**
     * Daftar tenant terpaginasi dengan agregasi SQL subquery (tanpa N+1 query),
     * lengkap dengan tahap funnel & pesan follow-up WhatsApp kontekstual.
     */
    public function getTenantRows(
        string $segment = 'all',
        string $search = '',
        string $sort = 'newest',
        int $perPage = 15,
    ): LengthAwarePaginator {
        $segment = in_array($segment, self::VALID_SEGMENTS, true) ? $segment : 'all';
        $sort = in_array($sort, self::VALID_SORTS, true) ? $sort : 'newest';
        $perPage = max(5, min($perPage, 50));

        $query = $this->baseAggregatedTenantQuery();

        if ($search !== '') {
            $like = '%'.addcslashes($search, '%_\\').'%';
            $query->where(function (Builder $q) use ($like): void {
                $q->where('tenants.name', 'like', $like)
                    ->orWhere('tenants.slug', 'like', $like)
                    ->orWhere('tenants.phone', 'like', $like)
                    ->orWhere('owner_agg.owner_name', 'like', $like)
                    ->orWhere('owner_agg.owner_email', 'like', $like);
            });
        }

        $now = now();
        $sevenDaysFromNow = $now->copy()->addDays(7);

        match ($segment) {
            'stuck_zero_products' => $query->whereRaw('COALESCE(prod_agg.products_count, 0) = 0'),
            'no_transactions' => $query
                ->whereRaw('COALESCE(prod_agg.products_count, 0) > 0')
                ->whereRaw('COALESCE(trx_agg.pos_trx_count, 0) = 0'),
            'expiring_soon' => $query
                ->whereNotNull('tenants.subscription_expires_at')
                ->whereBetween('tenants.subscription_expires_at', [$now, $sevenDaysFromNow]),
            'active_pos' => $query->whereRaw('COALESCE(trx_agg.pos_trx_count, 0) > 0'),
            'ppob_active' => $query->whereRaw('COALESCE(ppob_agg.ppob_trx_count, 0) > 0'),
            'paid_pro' => $query
                ->whereIn('tenants.subscription_tier', ['pro', 'premium'])
                ->where(function (Builder $q) use ($now): void {
                    $q->whereNull('tenants.subscription_expires_at')
                        ->orWhere('tenants.subscription_expires_at', '>', $now);
                }),
            default => null,
        };

        match ($sort) {
            'gmv_desc' => $query->orderByRaw('COALESCE(trx_agg.pos_gmv, 0) DESC')->orderByDesc('tenants.id'),
            'trx_desc' => $query->orderByRaw('COALESCE(trx_agg.pos_trx_count, 0) DESC')->orderByDesc('tenants.id'),
            'products_desc' => $query->orderByRaw('COALESCE(prod_agg.products_count, 0) DESC')->orderByDesc('tenants.id'),
            'last_active' => $query->orderByRaw('trx_agg.last_trx_at IS NULL ASC, trx_agg.last_trx_at DESC'),
            default => $query->orderByDesc('tenants.created_at'),
        };

        return $query
            ->paginate($perPage)
            ->withQueryString()
            ->through(fn (object $row): array => $this->formatTenantRow($row));
    }

    /**
     * Ambil 5 toko dengan GMV tertinggi untuk insight pola pelanggan terbaik.
     *
     * @return array<int, array<string, mixed>>
     */
    public function getTopTenants(int $limit = 5): array
    {
        return $this->baseAggregatedTenantQuery()
            ->whereRaw('COALESCE(trx_agg.pos_trx_count, 0) > 0 OR COALESCE(ppob_agg.ppob_trx_count, 0) > 0')
            ->orderByRaw('COALESCE(trx_agg.pos_gmv, 0) DESC')
            ->limit($limit)
            ->get()
            ->map(fn (object $row): array => $this->formatTenantRow($row))
            ->values()
            ->all();
    }

    private function baseAggregatedTenantQuery(): Builder
    {
        $productsSub = DB::table('products')
            ->selectRaw('tenant_id, COUNT(*) as products_count')
            ->whereNull('deleted_at')
            ->groupBy('tenant_id');

        $trxSub = DB::table('transactions')
            ->selectRaw('tenant_id, COUNT(*) as pos_trx_count, COALESCE(SUM(total_amount), 0) as pos_gmv, MAX(created_at) as last_trx_at')
            ->groupBy('tenant_id');

        $ppobSub = DB::table('orders')
            ->selectRaw('tenant_id, COUNT(*) as ppob_trx_count, COALESCE(SUM(ppob_platform_margin), 0) as ppob_platform_revenue')
            ->whereNotNull('digiflazz_ref_id')
            ->groupBy('tenant_id');

        $kasbonSub = DB::table('customer_receivables')
            ->selectRaw("tenant_id, COUNT(*) as kasbon_count, COALESCE(SUM(CASE WHEN status != 'paid' THEN remaining_amount ELSE 0 END), 0) as kasbon_outstanding")
            ->groupBy('tenant_id');

        $ownerSub = DB::table('tenant_users')
            ->join('users', 'users.id', '=', 'tenant_users.user_id')
            ->selectRaw('tenant_users.tenant_id, MIN(users.name) as owner_name, MIN(users.email) as owner_email')
            ->where('tenant_users.role', 'owner')
            ->groupBy('tenant_users.tenant_id');

        return DB::table('tenants')
            ->leftJoinSub($productsSub, 'prod_agg', 'prod_agg.tenant_id', '=', 'tenants.id')
            ->leftJoinSub($trxSub, 'trx_agg', 'trx_agg.tenant_id', '=', 'tenants.id')
            ->leftJoinSub($ppobSub, 'ppob_agg', 'ppob_agg.tenant_id', '=', 'tenants.id')
            ->leftJoinSub($kasbonSub, 'kasbon_agg', 'kasbon_agg.tenant_id', '=', 'tenants.id')
            ->leftJoinSub($ownerSub, 'owner_agg', 'owner_agg.tenant_id', '=', 'tenants.id')
            ->select([
                'tenants.id',
                'tenants.name',
                'tenants.slug',
                'tenants.phone',
                'tenants.city',
                'tenants.subscription_status',
                'tenants.subscription_tier',
                'tenants.subscription_expires_at',
                'tenants.ppob_balance',
                'tenants.created_at',
                DB::raw('COALESCE(prod_agg.products_count, 0) as products_count'),
                DB::raw('COALESCE(trx_agg.pos_trx_count, 0) as pos_trx_count'),
                DB::raw('COALESCE(trx_agg.pos_gmv, 0) as pos_gmv'),
                'trx_agg.last_trx_at',
                DB::raw('COALESCE(ppob_agg.ppob_trx_count, 0) as ppob_trx_count'),
                DB::raw('COALESCE(ppob_agg.ppob_platform_revenue, 0) as ppob_platform_revenue'),
                DB::raw('COALESCE(kasbon_agg.kasbon_count, 0) as kasbon_count'),
                DB::raw('COALESCE(kasbon_agg.kasbon_outstanding, 0) as kasbon_outstanding'),
                'owner_agg.owner_name',
                'owner_agg.owner_email',
            ]);
    }

    /**
     * Format satu baris toko beserta klasifikasi tahap funnel & link WhatsApp aman.
     *
     * @return array<string, mixed>
     */
    private function formatTenantRow(object $row): array
    {
        $productsCount = (int) $row->products_count;
        $posTrxCount = (int) $row->pos_trx_count;
        $ppobTrxCount = (int) $row->ppob_trx_count;
        $kasbonCount = (int) $row->kasbon_count;
        $tier = (string) ($row->subscription_tier ?: 'free');
        $expiresAt = $row->subscription_expires_at ? Carbon::parse($row->subscription_expires_at) : null;
        $now = now();

        $isPaidPro = in_array($tier, ['pro', 'premium'], true)
            && ($expiresAt === null || $expiresAt->isFuture());
        $isExpiringSoon = $expiresAt !== null
            && $expiresAt->isFuture()
            && $expiresAt->lte($now->copy()->addDays(7));

        [$stageKey, $stageLabel, $recommendedAction] = $this->resolveFunnelStage(
            productsCount: $productsCount,
            posTrxCount: $posTrxCount,
            ppobTrxCount: $ppobTrxCount,
            kasbonCount: $kasbonCount,
            isPaidPro: $isPaidPro,
            isExpiringSoon: $isExpiringSoon,
        );

        $ownerName = trim((string) ($row->owner_name ?: $row->name));
        $waMessage = $this->buildFollowUpMessage($stageKey, $ownerName, (string) $row->name);
        $waPhone = $this->normalizeWhatsappPhone($row->phone);

        return [
            'id' => (int) $row->id,
            'name' => (string) $row->name,
            'slug' => (string) $row->slug,
            'city' => $row->city ? (string) $row->city : null,
            'phone' => $row->phone ? (string) $row->phone : null,
            'owner_name' => $row->owner_name ? (string) $row->owner_name : null,
            'owner_email' => $row->owner_email ? (string) $row->owner_email : null,
            'subscription_status' => (string) ($row->subscription_status ?: 'active'),
            'subscription_tier' => $tier,
            'is_paid_pro' => $isPaidPro,
            'is_expiring_soon' => $isExpiringSoon,
            'subscription_expires_at' => $expiresAt?->toIso8601String(),
            'expires_human' => $expiresAt?->diffForHumans(),
            'ppob_balance' => (float) ($row->ppob_balance ?? 0),
            'products_count' => $productsCount,
            'pos_trx_count' => $posTrxCount,
            'pos_gmv' => (float) $row->pos_gmv,
            'last_trx_human' => $row->last_trx_at ? Carbon::parse($row->last_trx_at)->diffForHumans() : null,
            'ppob_trx_count' => $ppobTrxCount,
            'ppob_platform_revenue' => (float) $row->ppob_platform_revenue,
            'kasbon_count' => $kasbonCount,
            'kasbon_outstanding' => (float) $row->kasbon_outstanding,
            'created_at_human' => $row->created_at ? Carbon::parse($row->created_at)->diffForHumans() : '-',
            'stage_key' => $stageKey,
            'stage_label' => $stageLabel,
            'recommended_action' => $recommendedAction,
            'whatsapp_url' => $waPhone !== null
                ? 'https://wa.me/'.$waPhone.'?text='.rawurlencode($waMessage)
                : null,
            'whatsapp_message' => $waMessage,
        ];
    }

    /**
     * @return array{0: string, 1: string, 2: string}
     */
    private function resolveFunnelStage(
        int $productsCount,
        int $posTrxCount,
        int $ppobTrxCount,
        int $kasbonCount,
        bool $isPaidPro,
        bool $isExpiringSoon,
    ): array {
        if ($isExpiringSoon) {
            return ['expiring_soon', 'Hampir Habis', 'Follow-up perpanjang / upgrade Pro Tahunan'];
        }

        if ($isPaidPro) {
            return ['paid_pro', 'Pelanggan Pro', 'Tawarkan program referral & aktivasi PPOB'];
        }

        if ($productsCount === 0) {
            return ['stuck_zero_products', 'Macet 0 Produk', 'Bantu input 10–20 produk pertama via WA'];
        }

        if ($posTrxCount === 0) {
            return ['no_transactions', 'Belum Transaksi', 'Ajak coba 1 transaksi kasir & cetak struk'];
        }

        if ($ppobTrxCount > 0 || $kasbonCount > 0) {
            return ['power_user', 'Aktif + Fitur', 'Siap ditawarkan upgrade MejaKas Pro'];
        }

        return ['active_pos', 'Aktif Kasir', 'Kenalkan fitur Kasbon WA & margin PPOB'];
    }

    private function buildFollowUpMessage(string $stageKey, string $ownerName, string $storeName): string
    {
        return match ($stageKey) {
            'stuck_zero_products' => "Halo Kak {$ownerName} dari {$storeName}, saya dari tim MejaKas. Kami lihat toko Kakak sudah terdaftar tapi belum sempat input produk. Kalau mau, cukup kirim foto nota/daftar barang saja—tim kami siap bantu inputkan gratis agar bisa langsung pakai kasirnya!",
            'no_transactions' => "Halo Kak {$ownerName} ({$storeName}), mantap produknya sudah masuk di MejaKas! Ada kendala saat mencoba transaksi kasir pertama? Kalau butuh panduan singkat 2 menit, balas pesan ini ya Kak.",
            'expiring_soon' => "Halo Kak {$ownerName} ({$storeName}), masa aktif paket MejaKas toko Kakak segera berakhir. Yuk lanjut ke paket Pro Tahunan (hemat 2 bulan + biaya platform PPOB lebih murah Rp 200/trx). Mau saya bantu aktifkan?",
            'power_user' => "Halo Kak {$ownerName} ({$storeName}), terima kasih sudah aktif memakai MejaKas! Karena transaksi toko Kakak sudah rutin, upgrade ke MejaKas Pro bisa menghemat biaya PPOB dan membuka fitur laporan lengkap. Mau info paket hematnya?",
            'paid_pro' => "Halo Kak {$ownerName} ({$storeName}), terima kasih sudah berlangganan MejaKas Pro! Bagaimana pengalaman pakai kasir & PPOB sejauh ini? Jika ada rekan pemilik toko yang butuh kasir, kami ada bonus referral khusus untuk Kakak.",
            default => "Halo Kak {$ownerName} ({$storeName}), keren transaksinya di MejaKas sudah jalan! Sudah coba fitur Kasbon Tagih WA dan menu PPOB untuk tambahan untung harian toko? Kalau butuh panduan, kabari ya Kak.",
        };
    }

    /**
     * Normalisasi nomor HP Indonesia ke format E.164 tanpa '+' (mis. 628123456789)
     * agar aman disisipkan ke tautan https://wa.me/.
     */
    public function normalizeWhatsappPhone(?string $phone): ?string
    {
        if (! $phone) {
            return null;
        }

        $digits = preg_replace('/\D+/', '', $phone) ?? '';
        if ($digits === '' || strlen($digits) < 9 || strlen($digits) > 15) {
            return null;
        }

        if (str_starts_with($digits, '0')) {
            $digits = '62'.substr($digits, 1);
        } elseif (str_starts_with($digits, '8')) {
            $digits = '62'.$digits;
        }

        return $digits;
    }
}
