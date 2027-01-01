<?php

namespace App\Services;

use App\Models\Order;
use App\Models\Tenant;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

/**
 * Single source of truth untuk rekonsiliasi status transaksi PPOB Digiflazz
 * (dipakai seragam oleh Webhook Digiflazz, Scheduler Auto-Reconcile, dan Cek Status manual).
 *
 * Keamanan & Konkurensi:
 * - Row-level lock (`lockForUpdate`) pada baris `orders` untuk mencegah race condition
 *   antara webhook, cron, dan klik manual secara bersamaan.
 * - State machine idempotent: transaksi final (`Sukses`/`Gagal`) tidak di-refund ganda.
 * - Refund saldo toko diproteksi kunci referensi unik `refund:{ref_id}` di PpobWalletService.
 */
class PpobReconciliationService
{
    public function __construct(
        private readonly PpobWalletService $wallet,
        private readonly DigiflazzService $digiflazz,
    ) {}

    /**
     * Terapkan payload status dari Digiflazz ke Order PPOB secara atomik & idempotent.
     *
     * @param  array<string, mixed>  $providerData
     * @return array{
     *     order: Order,
     *     changed: bool,
     *     status: string,
     *     refunded: bool,
     * }
     */
    public function applyStatusUpdate(
        Order $order,
        array $providerData,
        string $source = 'manual',
        ?int $actorUserId = null,
    ): array {
        $rawStatus = trim((string) ($providerData['status'] ?? ''));
        if ($rawStatus === '') {
            return [
                'order' => $order,
                'changed' => false,
                'status' => (string) ($order->digiflazz_status ?? 'Pending'),
                'refunded' => false,
            ];
        }

        $normalized = strtolower($rawStatus);
        $canonicalStatus = match ($normalized) {
            'sukses' => 'Sukses',
            'gagal' => 'Gagal',
            default => 'Pending',
        };
        $orderStatus = match ($normalized) {
            'sukses' => 'completed',
            'gagal' => 'cancelled',
            default => 'processing',
        };

        $incomingSn = isset($providerData['sn']) && trim((string) $providerData['sn']) !== ''
            ? trim((string) $providerData['sn'])
            : null;
        $incomingMessage = isset($providerData['message']) && trim((string) $providerData['message']) !== ''
            ? trim((string) $providerData['message'])
            : null;

        $result = DB::transaction(function () use (
            $order,
            $canonicalStatus,
            $orderStatus,
            $incomingSn,
            $incomingMessage,
            $source,
            $actorUserId
        ): array {
            /** @var Order $locked */
            $locked = Order::where('id', $order->id)->lockForUpdate()->firstOrFail();

            if ($locked->type !== 'ppob') {
                return [
                    'order' => $locked,
                    'changed' => false,
                    'status' => (string) ($locked->digiflazz_status ?? ''),
                    'refunded' => false,
                ];
            }

            $previousStatus = strtolower((string) ($locked->digiflazz_status ?? 'pending'));
            $isAlreadyFinal = in_array($previousStatus, ['sukses', 'gagal'], true);

            // Idempotent guard: jangan turunkan status final kembali ke Pending atau ubah Sukses <-> Gagal
            if ($isAlreadyFinal) {
                $snUpdated = false;
                if ($previousStatus === 'sukses' && empty($locked->digiflazz_sn) && $incomingSn !== null) {
                    $locked->update(['digiflazz_sn' => $incomingSn]);
                    $snUpdated = true;
                }

                return [
                    'order' => $locked,
                    'changed' => $snUpdated,
                    'status' => (string) $locked->digiflazz_status,
                    'refunded' => false,
                ];
            }

            $updates = [
                'status' => $orderStatus,
                'digiflazz_status' => $canonicalStatus,
                'digiflazz_message' => $incomingMessage ?? $locked->digiflazz_message,
                'digiflazz_sn' => $incomingSn ?? $locked->digiflazz_sn,
            ];

            $isB2cMidtransOrder = ! empty($locked->midtrans_order_id);

            // Order B2C marketplace (bayar via Midtrans) yang gagal -> masuk antrian refund Admin (/admin/ppob-finance)
            $markedB2cRefund = false;
            if ($canonicalStatus === 'Gagal' && $isB2cMidtransOrder && $locked->payment_status === 'paid') {
                $updates['payment_status'] = 'refund_pending';
                $markedB2cRefund = true;
            }

            $changed = $locked->status !== $orderStatus
                || strtolower((string) $locked->digiflazz_status) !== strtolower($canonicalStatus)
                || ($incomingSn !== null && $locked->digiflazz_sn !== $incomingSn)
                || $markedB2cRefund;

            if ($changed) {
                $locked->update($updates);
            }

            $refunded = $markedB2cRefund;

            // Auto-refund atomik & idempotent untuk order Dompet PPOB Toko (B2B, non-Midtrans)
            if ($canonicalStatus === 'Gagal' && ! $isB2cMidtransOrder && $locked->tenant_id !== null && $locked->digiflazz_ref_id) {
                $storeCost = round(
                    (float) ($locked->ppob_seller_price ?? 0) + (float) ($locked->ppob_platform_margin ?? 0),
                    2,
                );

                if ($storeCost > 0) {
                    $tenant = Tenant::find($locked->tenant_id);
                    if ($tenant) {
                        $this->wallet->refund(
                            tenant: $tenant,
                            amount: $storeCost,
                            referenceCode: 'refund:'.$locked->digiflazz_ref_id,
                            userId: $actorUserId ?? $locked->user_id,
                            orderId: $locked->id,
                            notes: "Auto-refund gagal ({$source}) {$locked->order_number}",
                        );
                        $refunded = true;
                    }
                }
            }

            if ($changed || $refunded) {
                Log::info('PPOB order status reconciled', [
                    'source' => $source,
                    'order_id' => $locked->id,
                    'order_number' => $locked->order_number,
                    'ref_id' => $locked->digiflazz_ref_id,
                    'tenant_id' => $locked->tenant_id,
                    'previous_status' => $previousStatus,
                    'new_status' => $canonicalStatus,
                    'has_sn' => ! empty($locked->digiflazz_sn),
                    'refunded' => $refunded,
                ]);
            }

            return [
                'order' => $locked,
                'changed' => $changed,
                'status' => $canonicalStatus,
                'refunded' => $refunded,
            ];
        });

        return $result;
    }

    /**
     * Cek status satu transaksi PPOB ke API Digiflazz lalu terapkan pembaruannya secara atomik.
     *
     * @return array{
     *     order: Order,
     *     changed: bool,
     *     status: string,
     *     refunded: bool,
     *     reachable: bool,
     * }
     */
    public function reconcileOrder(
        Order $order,
        string $source = 'reconcile',
        ?int $actorUserId = null,
    ): array {
        if (! $order->digiflazz_ref_id) {
            return [
                'order' => $order,
                'changed' => false,
                'status' => (string) ($order->digiflazz_status ?? 'Pending'),
                'refunded' => false,
                'reachable' => false,
            ];
        }

        $df = $this->digiflazz->checkStatus($order->digiflazz_ref_id);
        if (! is_array($df) || ! isset($df['status'])) {
            return [
                'order' => $order,
                'changed' => false,
                'status' => (string) ($order->digiflazz_status ?? 'Pending'),
                'refunded' => false,
                'reachable' => false,
            ];
        }

        $applied = $this->applyStatusUpdate($order, $df, $source, $actorUserId);

        return [...$applied, 'reachable' => true];
    }

    /**
     * Rekonsiliasi batch untuk semua transaksi PPOB yang masih Pending.
     * Dibatasi umur (minAgeMinutes..maxAgeHours) & batch limit agar hemat beban server
     * dan ramah terhadap rate limit API Digiflazz.
     *
     * @return array{checked: int, completed: int, failed_refunded: int, still_pending: int, errors: int}
     */
    public function reconcilePendingOrders(
        int $minAgeMinutes = 2,
        int $maxAgeHours = 24,
        int $limit = 40,
    ): array {
        $metrics = [
            'checked' => 0,
            'completed' => 0,
            'failed_refunded' => 0,
            'still_pending' => 0,
            'errors' => 0,
        ];

        $pendingOrders = Order::query()
            ->where('type', 'ppob')
            ->whereNotNull('digiflazz_ref_id')
            ->where(function ($q) {
                $q->whereNull('digiflazz_status')
                    ->orWhereIn('digiflazz_status', ['Pending', 'pending', 'Processing', 'processing']);
            })
            ->where('created_at', '<=', now()->subMinutes(max(0, $minAgeMinutes)))
            ->where('created_at', '>=', now()->subHours(max(1, $maxAgeHours)))
            ->orderBy('created_at')
            ->limit(max(1, min($limit, 100)))
            ->get();

        $total = $pendingOrders->count();
        foreach ($pendingOrders as $index => $order) {
            try {
                $res = $this->reconcileOrder($order, 'reconcile');
                $metrics['checked']++;

                if (! $res['reachable']) {
                    $metrics['errors']++;
                } elseif (strtolower($res['status']) === 'sukses') {
                    $metrics['completed']++;
                } elseif (strtolower($res['status']) === 'gagal') {
                    $metrics['failed_refunded']++;
                } else {
                    $metrics['still_pending']++;
                }
            } catch (\Throwable $e) {
                $metrics['errors']++;
                Log::error('PPOB auto-reconcile error', [
                    'order_id' => $order->id,
                    'ref_id' => $order->digiflazz_ref_id,
                    'error' => $e->getMessage(),
                ]);
            }

            // Jeda ringan 150ms antar request agar tidak memicu burst rate-limit Digiflazz
            if ($index < $total - 1 && ! app()->runningUnitTests()) {
                usleep(150_000);
            }
        }

        return $metrics;
    }
}
