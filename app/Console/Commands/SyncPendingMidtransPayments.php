<?php

namespace App\Console\Commands;

use App\Models\Order;
use App\Models\Subscription;
use App\Services\BillingService;
use App\Services\OrderPaymentSyncService;
use Illuminate\Console\Command;

class SyncPendingMidtransPayments extends Command
{
    protected $signature = 'payments:sync-midtrans {--hours=48 : Sinkronkan transaksi pending dalam N jam terakhir}';

    protected $description = 'Sinkronkan otomatis pesanan (Marketplace/PPOB) dan langganan yang masih menunggu pembayaran dari Midtrans';

    public function handle(OrderPaymentSyncService $paymentSync, BillingService $billing): int
    {
        $hours = max(1, (int) $this->option('hours'));
        $since = now()->subHours($hours);

        $orders = Order::whereIn('payment_status', ['unpaid', 'pending'])
            ->where(function ($q) {
                $q->whereNotNull('midtrans_transaction_id')
                    ->orWhereNotNull('midtrans_order_id');
            })
            ->where('created_at', '>=', $since)
            ->get();

        $ordersPaid = 0;
        $ordersFailed = 0;

        foreach ($orders as $order) {
            $before = $order->payment_status;
            $paymentSync->syncOrder($order);
            $order->refresh();

            if ($before !== 'paid' && $order->payment_status === 'paid') {
                $ordersPaid++;
            } elseif ($before !== 'failed' && $order->payment_status === 'failed') {
                $ordersFailed++;
            }
        }

        $subscriptions = Subscription::where('status', 'pending')
            ->whereNotNull('midtrans_order_id')
            ->whereNotNull('payment_method')
            ->where('created_at', '>=', $since)
            ->get();

        $subsPaid = 0;
        $subsClosed = 0;

        foreach ($subscriptions as $subscription) {
            $result = $billing->syncPendingSubscription($subscription);
            if ($result === 'paid') {
                $subsPaid++;
            } elseif (in_array($result, ['expired', 'cancelled'], true)) {
                $subsClosed++;
            }
        }

        $this->info(sprintf(
            'Midtrans sync selesai — Orders diperiksa: %d (lunas: %d, gagal/expired: %d) | Langganan diperiksa: %d (lunas: %d, expired/batal: %d)',
            $orders->count(),
            $ordersPaid,
            $ordersFailed,
            $subscriptions->count(),
            $subsPaid,
            $subsClosed,
        ));

        return self::SUCCESS;
    }
}
