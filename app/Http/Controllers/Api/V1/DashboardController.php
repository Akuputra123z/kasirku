<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Product;
use App\Models\Shift;
use App\Models\Transaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DashboardController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $todayTransactions = Transaction::whereDate('created_at', today())
            ->where('status', 'completed')
            ->with('paymentMethod:id,name,type')
            ->get();

        $todayRevenue = round((float) $todayTransactions->sum('total_amount'), 2);
        $todayCount = $todayTransactions->count();

        $paymentBreakdown = $todayTransactions
            ->groupBy(fn ($t) => $t->paymentMethod?->name ?? 'Lainnya')
            ->map(fn ($group, $name) => [
                'name' => $name,
                'count' => $group->count(),
                'total' => round((float) $group->sum('total_amount'), 2),
            ])
            ->values();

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
            ->first();

        return response()->json([
            'today_revenue' => $todayRevenue,
            'today_transactions' => $todayCount,
            'total_products' => Product::where('status', 'active')->count(),
            'low_stock_count' => Product::where('status', 'active')->where('stock', '<=', 5)->count(),
            'low_stock_products' => $lowStockProducts,
            'payment_breakdown' => $paymentBreakdown,
            'active_shift' => $activeShift ? [
                'id' => $activeShift->id,
                'start_time' => $activeShift->start_time?->toIso8601String(),
                'starting_cash' => (float) $activeShift->starting_cash,
            ] : null,
        ]);
    }
}
