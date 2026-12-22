<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\Tenant;
use App\Services\DigiflazzService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;
use Inertia\Inertia;
use Inertia\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

class PpobFinanceController extends Controller
{
    public function index(Request $request): Response
    {
        $month = (string) $request->query('month', now()->format('Y-m'));
        try {
            $periodStart = Carbon::createFromFormat('Y-m', $month)->startOfMonth();
        } catch (\Throwable) {
            $periodStart = now()->startOfMonth();
            $month = $periodStart->format('Y-m');
        }
        $periodEnd = $periodStart->copy()->endOfMonth();

        if ($request->boolean('refresh_balance')) {
            Cache::forget('admin:digiflazz:balance:v2');
        }

        // Cache live Digiflazz balance for 2 minutes to avoid rate-limiting on dashboard refreshes.
        $digiflazzBalance = Cache::remember('admin:digiflazz:balance:v2', 120, function (): ?float {
            try {
                $svc = new DigiflazzService;
                $bal = $svc->checkBalance();

                return is_array($bal) && isset($bal['deposit'])
                    ? (float) $bal['deposit']
                    : null;
            } catch (\Throwable $e) {
                Log::warning('Admin PPOB Finance: failed to check Digiflazz balance', [
                    'error' => $e->getMessage(),
                ]);

                return null;
            }
        });

        $successStatuses = ['Sukses', 'sukses', 'success'];

        $successBase = Order::where('type', 'ppob')
            ->whereIn('digiflazz_status', $successStatuses);

        $todayProfit = (float) (clone $successBase)
            ->whereDate('created_at', today())
            ->sum('ppob_platform_margin');

        $monthQuery = (clone $successBase)
            ->whereBetween('created_at', [$periodStart, $periodEnd]);

        $monthProfit = (float) (clone $monthQuery)->sum('ppob_platform_margin');
        $monthGmv = (float) (clone $monthQuery)->sum('total');
        $monthTrxCount = (int) (clone $monthQuery)->count();

        $totalProfit = (float) (clone $successBase)->sum('ppob_platform_margin');
        $totalGmv = (float) (clone $successBase)->sum('total');

        // Channel breakdown for selected month (B2B = payment_method Tunai/QRIS/Transfer on store-ppob, B2C = midtrans_order_id present)
        $monthB2cProfit = (float) (clone $monthQuery)->whereNotNull('midtrans_order_id')->sum('ppob_platform_margin');
        $monthB2bProfit = max(0.0, $monthProfit - $monthB2cProfit);

        $totalStoreBalances = (float) Tenant::sum('ppob_balance');

        $liquidityStatus = 'healthy';
        $liquidityMessage = 'Likuiditas sehat. Saldo Digiflazz mencukupi seluruh dana titipan toko.';
        if ($digiflazzBalance === null) {
            $liquidityStatus = 'unknown';
            $liquidityMessage = 'Gagal membaca saldo Digiflazz saat ini. Klik Refresh Saldo untuk mencoba lagi.';
        } elseif ($digiflazzBalance < $totalStoreBalances) {
            $liquidityStatus = 'critical';
            $liquidityMessage = 'KRITIS: Saldo Digiflazz lebih kecil dari total dana titipan toko! Segera top-up deposit Digiflazz.';
        } elseif ($digiflazzBalance < 500000 || ($totalStoreBalances > 0 && $digiflazzBalance < ($totalStoreBalances * 1.3))) {
            $liquidityStatus = 'warning';
            $liquidityMessage = 'Saldo Digiflazz mulai menipis (di bawah Rp 500.000 atau buffer 30%). Disarankan segera isi deposit.';
        }

        $storeWallets = Tenant::query()
            ->where('ppob_balance', '>', 0)
            ->orWhereHas('orders', fn ($q) => $q->where('type', 'ppob'))
            ->orderByDesc('ppob_balance')
            ->limit(100)
            ->get(['id', 'name', 'slug', 'subscription_status', 'ppob_balance'])
            ->map(fn (Tenant $t) => [
                'id' => $t->id,
                'name' => $t->name,
                'slug' => $t->slug,
                'subscription_status' => $t->subscription_status,
                'ppob_balance' => (float) ($t->ppob_balance ?? 0),
            ])
            ->values();

        $pendingRefunds = Order::where('type', 'ppob')
            ->where('payment_status', 'refund_pending')
            ->with(['user:id,name,email', 'items'])
            ->latest()
            ->limit(50)
            ->get()
            ->map(fn (Order $o) => [
                'id' => $o->id,
                'order_number' => $o->order_number,
                'buyer_name' => $o->user?->name ?? $o->recipient_name,
                'buyer_email' => $o->user?->email ?? '',
                'product_name' => $o->items->first()?->product_name ?? $o->ppob_buyer_sku_code,
                'customer_no' => $o->customer_phone,
                'total' => (float) $o->total,
                'digiflazz_message' => $o->digiflazz_message,
                'created_at' => $o->created_at?->toIso8601String(),
            ])
            ->values();

        $recentTransactions = Order::where('type', 'ppob')
            ->whereBetween('created_at', [$periodStart, $periodEnd])
            ->with(['tenant:id,name', 'items'])
            ->latest()
            ->limit(50)
            ->get()
            ->map(fn (Order $o) => [
                'id' => $o->id,
                'order_number' => $o->order_number,
                'channel' => $o->midtrans_order_id ? 'B2C Pembeli' : 'B2B Toko',
                'tenant_name' => $o->midtrans_order_id ? 'Mejakas Marketplace' : ($o->tenant?->name ?? '-'),
                'product_name' => $o->items->first()?->product_name ?? $o->ppob_buyer_sku_code,
                'customer_no' => $o->customer_phone ?? '',
                'total' => (float) $o->total,
                'seller_price' => (float) ($o->ppob_seller_price ?? 0),
                'platform_margin' => (float) ($o->ppob_platform_margin ?? 0),
                'payment_status' => $o->payment_status,
                'digiflazz_status' => $o->digiflazz_status ?? 'Pending',
                'created_at' => $o->created_at?->toIso8601String(),
            ])
            ->values();

        return Inertia::render('admin/ppob-finance/index', [
            'month' => $month,
            'summary' => [
                'today_profit' => $todayProfit,
                'month_profit' => $monthProfit,
                'month_b2b_profit' => $monthB2bProfit,
                'month_b2c_profit' => $monthB2cProfit,
                'month_gmv' => $monthGmv,
                'month_trx_count' => $monthTrxCount,
                'total_profit' => $totalProfit,
                'total_gmv' => $totalGmv,
                'digiflazz_balance' => $digiflazzBalance,
                'total_store_balances' => $totalStoreBalances,
                'liquidity_status' => $liquidityStatus,
                'liquidity_message' => $liquidityMessage,
                'pending_refunds_count' => $pendingRefunds->count(),
            ],
            'storeWallets' => $storeWallets,
            'pendingRefunds' => $pendingRefunds,
            'recentTransactions' => $recentTransactions,
        ]);
    }

    public function export(Request $request): StreamedResponse
    {
        $month = (string) $request->query('month', now()->format('Y-m'));
        try {
            $periodStart = Carbon::createFromFormat('Y-m', $month)->startOfMonth();
        } catch (\Throwable) {
            $periodStart = now()->startOfMonth();
            $month = $periodStart->format('Y-m');
        }
        $periodEnd = $periodStart->copy()->endOfMonth();

        $fileName = "laporan-keuangan-ppob-{$month}.csv";

        return response()->streamDownload(function () use ($periodStart, $periodEnd): void {
            $out = fopen('php://output', 'w');
            // UTF-8 BOM for Microsoft Excel compatibility
            fwrite($out, "\xEF\xBB\xBF");

            fputcsv($out, [
                'Tanggal',
                'Invoice',
                'Channel',
                'Toko',
                'Produk',
                'Nomor Tujuan',
                'GMV (Total Bayar)',
                'Modal Digiflazz',
                'Profit Bersih Mejakas (Objek Pajak)',
                'Status Bayar',
                'Status Provider',
                'SN / Token',
            ]);

            Order::where('type', 'ppob')
                ->whereBetween('created_at', [$periodStart, $periodEnd])
                ->with(['tenant:id,name', 'items'])
                ->orderBy('created_at')
                ->chunk(200, function ($orders) use ($out): void {
                    foreach ($orders as $o) {
                        fputcsv($out, [
                            $o->created_at?->format('Y-m-d H:i:s'),
                            $o->order_number,
                            $o->midtrans_order_id ? 'B2C Pembeli' : 'B2B Toko',
                            $o->midtrans_order_id ? 'Mejakas Marketplace' : ($o->tenant?->name ?? '-'),
                            $o->items->first()?->product_name ?? $o->ppob_buyer_sku_code,
                            '="'.$o->customer_phone.'"',
                            (float) $o->total,
                            (float) ($o->ppob_seller_price ?? 0),
                            (float) ($o->ppob_platform_margin ?? 0),
                            $o->payment_status,
                            $o->digiflazz_status ?? 'Pending',
                            $o->digiflazz_sn ?? '',
                        ]);
                    }
                });

            fclose($out);
        }, $fileName, [
            'Content-Type' => 'text/csv; charset=UTF-8',
        ]);
    }

    public function markRefunded(Order $order): RedirectResponse
    {
        if ($order->type !== 'ppob' || $order->payment_status !== 'refund_pending') {
            return back()->with('error', 'Pesanan ini tidak berada dalam antrian refund.');
        }

        $order->update([
            'payment_status' => 'refunded',
            'digiflazz_message' => trim(($order->digiflazz_message ?? '').' [Refund selesai oleh Admin pada '.now()->format('d M Y H:i').']'),
        ]);

        return back()->with('success', "Order {$order->order_number} berhasil ditandai sudah di-refund.");
    }
}
