<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\CustomerReceivable;
use App\Models\Product;
use App\Models\Shift;
use App\Models\Transaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DashboardController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $dayStart = now()->startOfDay();
        $dayEnd = now()->endOfDay();

        // Single index-friendly SQL aggregation grouped by payment method (avoids loading all Transaction rows into PHP memory).
        $breakdownRows = Transaction::query()
            ->leftJoin('payment_methods', 'transactions.payment_method_id', '=', 'payment_methods.id')
            ->where('transactions.status', 'completed')
            ->whereBetween('transactions.created_at', [$dayStart, $dayEnd])
            ->groupBy('transactions.payment_method_id', 'payment_methods.name')
            ->selectRaw("COALESCE(payment_methods.name, 'Lainnya') as method_name, COUNT(*) as tx_count, COALESCE(SUM(transactions.total_amount), 0) as tx_total")
            ->get();

        $todayRevenue = round((float) $breakdownRows->sum('tx_total'), 2);
        $todayCount = (int) $breakdownRows->sum('tx_count');

        $paymentBreakdown = $breakdownRows
            ->map(fn ($row) => [
                'name' => (string) $row->method_name,
                'count' => (int) $row->tx_count,
                'total' => round((float) $row->tx_total, 2),
            ])
            ->values();

        // Combine total active products & low stock count into 1 SQL query.
        $productStats = Product::where('status', 'active')
            ->selectRaw('COUNT(*) as total_products, COALESCE(SUM(CASE WHEN stock <= 5 THEN 1 ELSE 0 END), 0) as low_stock_count')
            ->first();

        $lowStockProducts = Product::where('status', 'active')
            ->where('stock', '<=', 5)
            ->orderBy('stock')
            ->take(10)
            ->get(['id', 'name', 'sku', 'stock', 'price'])
            ->map(fn ($p) => [
                'id' => $p->id,
                'name' => $p->name,
                'sku' => $p->sku,
                'stock' => (int) $p->stock,
                'price' => (float) $p->price,
            ]);

        $activeShift = Shift::where('user_id', $request->user()->id)
            ->whereNull('end_time')
            ->first(['id', 'start_time', 'starting_cash']);

        $receivableSummary = CustomerReceivable::whereIn('status', ['unpaid', 'partial'])
            ->selectRaw('COALESCE(SUM(remaining_amount), 0) as total, COUNT(*) as open_count, COUNT(DISTINCT customer_id) as customers_count')
            ->first();

        return response()->json([
            'today_revenue' => $todayRevenue,
            'today_transactions' => $todayCount,
            'total_products' => (int) ($productStats->total_products ?? 0),
            'low_stock_count' => (int) ($productStats->low_stock_count ?? 0),
            'low_stock_products' => $lowStockProducts,
            'payment_breakdown' => $paymentBreakdown,
            'total_receivables' => round((float) ($receivableSummary->total ?? 0), 2),
            'open_receivables_count' => (int) ($receivableSummary->open_count ?? 0),
            'receivable_customers_count' => (int) ($receivableSummary->customers_count ?? 0),
            'active_shift' => $activeShift ? [
                'id' => $activeShift->id,
                'start_time' => $activeShift->start_time?->toIso8601String(),
                'starting_cash' => (float) $activeShift->starting_cash,
            ] : null,
        ]);
    }
}
