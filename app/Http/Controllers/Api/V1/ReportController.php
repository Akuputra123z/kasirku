<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\CashExpense;
use App\Models\Transaction;
use Carbon\Carbon;
use Carbon\CarbonInterface;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class ReportController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $period = (string) $request->query('period', 'today');
        [$start, $end] = $this->resolveDateRange($period, $request->query('start_date'), $request->query('end_date'));

        $summaryRow = Transaction::where('status', 'completed')
            ->whereBetween('created_at', [$start, $end])
            ->selectRaw('
                COUNT(*) as total_transactions,
                COALESCE(SUM(subtotal_amount), 0) as total_subtotal,
                COALESCE(SUM(tax_amount), 0) as total_tax,
                COALESCE(SUM(discount_amount), 0) as total_discount,
                COALESCE(SUM(total_amount), 0) as total_revenue,
                COALESCE(AVG(total_amount), 0) as avg_transaction
            ')
            ->first();

        $paymentBreakdown = Transaction::where('status', 'completed')
            ->whereBetween('created_at', [$start, $end])
            ->with('paymentMethod:id,name,type')
            ->get(['id', 'payment_method_id', 'total_amount'])
            ->groupBy(fn ($t) => $t->paymentMethod?->name ?? 'Lainnya')
            ->map(fn ($group, $name) => [
                'name' => $name,
                'count' => $group->count(),
                'total' => round((float) $group->sum('total_amount'), 2),
            ])
            ->sortByDesc('total')
            ->values();

        $topProducts = DB::table('transaction_details')
            ->join('products', 'transaction_details.product_id', '=', 'products.id')
            ->join('transactions', 'transaction_details.transaction_id', '=', 'transactions.id')
            ->where('transactions.tenant_id', tenant_id())
            ->where('transactions.status', 'completed')
            ->whereBetween('transactions.created_at', [$start, $end])
            ->selectRaw('
                products.id,
                products.name,
                SUM(transaction_details.quantity) as total_qty,
                SUM(transaction_details.subtotal) as total_sales
            ')
            ->groupBy('products.id', 'products.name')
            ->orderByDesc('total_sales')
            ->limit(10)
            ->get()
            ->map(fn ($row) => [
                'id' => (int) $row->id,
                'name' => $row->name,
                'total_qty' => (int) $row->total_qty,
                'total_sales' => round((float) $row->total_sales, 2),
            ])
            ->values();

        $daily = Transaction::where('status', 'completed')
            ->whereBetween('created_at', [$start, $end])
            ->selectRaw('
                DATE(created_at) as date,
                COUNT(*) as count,
                COALESCE(SUM(total_amount), 0) as revenue
            ')
            ->groupBy(DB::raw('DATE(created_at)'))
            ->orderByDesc('date')
            ->limit(31)
            ->get()
            ->map(fn ($row) => [
                'date' => (string) $row->date,
                'count' => (int) $row->count,
                'revenue' => round((float) $row->revenue, 2),
            ])
            ->values();

        $chartSeries = $this->buildChartSeries($period, $start, $end, $daily);

        $canViewHpp = \App\Services\HppService::canViewHpp($request->user());

        // HPP (Cost of Goods Sold) memakai snapshot cost_price per item transaksi (immutable),
        // dengan fallback otomatis ke products.cost_price untuk transaksi lama sebelum migrasi.
        $costExpr = \App\Services\HppService::hasTransactionDetailCostColumn()
            ? 'COALESCE(transaction_details.cost_price, products.cost_price, 0)'
            : 'COALESCE(products.cost_price, 0)';

        $hppRow = $canViewHpp
            ? DB::table('transaction_details')
                ->join('transactions', 'transaction_details.transaction_id', '=', 'transactions.id')
                ->leftJoin('products', 'transaction_details.product_id', '=', 'products.id')
                ->where('transactions.tenant_id', tenant_id())
                ->where('transactions.status', 'completed')
                ->whereNull('transactions.voided_at')
                ->whereBetween('transactions.created_at', [$start, $end])
                ->selectRaw("
                    COALESCE(SUM(transaction_details.quantity * {$costExpr}), 0) as total_cogs,
                    COUNT(DISTINCT CASE WHEN {$costExpr} <= 0 THEN transaction_details.product_id END) as missing_hpp_products
                ")
                ->first()
            : null;
        $totalCogs = $canViewHpp ? (float) ($hppRow->total_cogs ?? 0) : 0.0;
        $missingHppProducts = $canViewHpp ? (int) ($hppRow->missing_hpp_products ?? 0) : 0;

        // Pengeluaran Operasional & Kas Keluar pada rentang tanggal
        $expenseBreakdown = CashExpense::whereBetween('expense_date', [$start, $end])
            ->selectRaw('category, COUNT(*) as count, COALESCE(SUM(amount), 0) as total')
            ->groupBy('category')
            ->orderByDesc('total')
            ->get()
            ->map(fn ($row) => [
                'category' => (string) $row->category,
                'count' => (int) $row->count,
                'total' => round((float) $row->total, 2),
            ])
            ->values();

        $totalExpenses = round((float) $expenseBreakdown->sum('total'), 2);

        $recentExpenses = CashExpense::with('user:id,name')
            ->whereBetween('expense_date', [$start, $end])
            ->latest('expense_date')
            ->limit(25)
            ->get()
            ->map(fn (CashExpense $e) => [
                'id' => $e->id,
                'shift_id' => $e->shift_id,
                'category' => $e->category,
                'amount' => (float) $e->amount,
                'notes' => $e->notes,
                'cashier_name' => $e->user?->name ?? '-',
                'expense_date' => $e->expense_date?->toIso8601String(),
            ])
            ->values();

        // Audit transaksi batal/void
        $voidSummary = Transaction::whereIn('status', ['cancelled', 'voided'])
            ->whereBetween('created_at', [$start, $end])
            ->selectRaw('COUNT(*) as voided_count, COALESCE(SUM(total_amount), 0) as voided_total')
            ->first();

        $totalRevenue = round((float) ($summaryRow->total_revenue ?? 0), 2);
        $totalCogs = round($totalCogs, 2);
        $grossProfit = $canViewHpp ? round($totalRevenue - $totalCogs, 2) : null;
        $netProfit = $canViewHpp ? round(($grossProfit ?? 0) - $totalExpenses, 2) : null;
        $grossMarginPct = ($canViewHpp && $totalRevenue > 0)
            ? round((($grossProfit ?? 0) / $totalRevenue) * 100, 1)
            : null;

        return response()->json([
            'period' => $period,
            'start_date' => $start->toDateString(),
            'end_date' => $end->toDateString(),
            'can_view_hpp' => $canViewHpp,
            'summary' => [
                'total_transactions' => (int) ($summaryRow->total_transactions ?? 0),
                'total_subtotal' => round((float) ($summaryRow->total_subtotal ?? 0), 2),
                'total_tax' => round((float) ($summaryRow->total_tax ?? 0), 2),
                'total_discount' => round((float) ($summaryRow->total_discount ?? 0), 2),
                'total_revenue' => $totalRevenue,
                'avg_transaction' => round((float) ($summaryRow->avg_transaction ?? 0), 2),
                'total_cogs' => $canViewHpp ? $totalCogs : null,
                'gross_profit' => $grossProfit,
                'gross_margin_pct' => $grossMarginPct,
                'missing_hpp_products' => $missingHppProducts,
                'total_expenses' => $totalExpenses,
                'net_profit' => $netProfit,
                'voided_count' => (int) ($voidSummary->voided_count ?? 0),
                'voided_total' => round((float) ($voidSummary->voided_total ?? 0), 2),
            ],
            'payment_breakdown' => $paymentBreakdown,
            'expense_breakdown' => $expenseBreakdown,
            'expenses' => $recentExpenses,
            'expense_categories' => CashExpense::CATEGORIES,
            'top_products' => $topProducts,
            'daily' => $daily,
            'chart_series' => $chartSeries,
        ]);
    }

    /**
     * @param  \Illuminate\Support\Collection<int, array{date: string, count: int, revenue: float}>  $daily
     * @return array<int, array{key: string, label: string, full_label: string, count: int, revenue: float}>
     */
    private function buildChartSeries(string $period, CarbonInterface $start, CarbonInterface $end, $daily): array
    {
        if ($period === 'today' || $start->isSameDay($end)) {
            $hourlyRows = Transaction::where('status', 'completed')
                ->whereBetween('created_at', [$start, $end])
                ->get(['created_at', 'total_amount'])
                ->groupBy(fn ($t) => (int) $t->created_at->format('G'));

            // 8 tiga-jaman (00-03, 03-06, ..., 21-24) agar grafik hari ini bersih & mudah dibaca
            $buckets = [];
            for ($h = 0; $h < 24; $h += 3) {
                $count = 0;
                $rev = 0.0;
                for ($offset = 0; $offset < 3; $offset++) {
                    $group = $hourlyRows->get($h + $offset);
                    if ($group) {
                        $count += $group->count();
                        $rev += (float) $group->sum('total_amount');
                    }
                }
                $from = str_pad((string) $h, 2, '0', STR_PAD_LEFT);
                $to = str_pad((string) ($h + 3), 2, '0', STR_PAD_LEFT);
                $buckets[] = [
                    'key' => $from,
                    'label' => $from.':00',
                    'full_label' => "$from:00 – $to:00",
                    'count' => $count,
                    'revenue' => round($rev, 2),
                ];
            }

            return $buckets;
        }

        $byDate = $daily->keyBy('date');
        $series = [];
        $cursor = $start->copy()->startOfDay();
        $last = $end->copy()->startOfDay();

        while ($cursor->lte($last) && count($series) < 31) {
            $dateStr = $cursor->toDateString();
            $row = $byDate->get($dateStr);
            $series[] = [
                'key' => $dateStr,
                'label' => $cursor->format('d/m'),
                'full_label' => $cursor->translatedFormat('D, d M Y'),
                'count' => (int) ($row['count'] ?? 0),
                'revenue' => round((float) ($row['revenue'] ?? 0), 2),
            ];
            $cursor = $cursor->addDay();
        }

        return $series;
    }

    /**
     * @return array{0: Carbon, 1: Carbon}
     */
    private function resolveDateRange(string $period, mixed $startDate, mixed $endDate): array
    {
        if (is_string($startDate) && $startDate !== '' && is_string($endDate) && $endDate !== '') {
            try {
                $s = Carbon::parse($startDate)->startOfDay();
                $e = Carbon::parse($endDate)->endOfDay();

                return $s->lte($e) ? [$s, $e] : [$e->copy()->startOfDay(), $s->copy()->endOfDay()];
            } catch (\Throwable) {
                // Fallback ke preset period jika format tanggal tidak valid.
            }
        }

        $now = now();

        return match ($period) {
            '7days' => [$now->copy()->subDays(6)->startOfDay(), $now->copy()->endOfDay()],
            '30days' => [$now->copy()->subDays(29)->startOfDay(), $now->copy()->endOfDay()],
            'month' => [$now->copy()->startOfMonth()->startOfDay(), $now->copy()->endOfDay()],
            default => [$now->copy()->startOfDay(), $now->copy()->endOfDay()],
        };
    }
}
