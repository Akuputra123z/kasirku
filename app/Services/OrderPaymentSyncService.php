<?php

namespace App\Services;

use App\Events\NewNotification;
use App\Jobs\ProcessPpobOrderAfterPayment;
use App\Models\Order;
use App\Notifications\NewOrder;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

class OrderPaymentSyncService
{
    public function __construct(
        private MidtransService $midtrans,
    ) {}

    /**
     * Ambil status terbaru dari Midtrans lalu sinkronkan order & payment.
     *
     * @return array<string, mixed>|null Raw response dari Midtrans jika berhasil.
     */
    public function syncOrder(Order $order): ?array
    {
        $midtransOrderId = $order->midtrans_order_id ?: $order->order_number;

        if (! $midtransOrderId) {
            return null;
        }

        $statusResponse = $this->midtrans->getTransactionStatus($midtransOrderId);

        if (! $statusResponse) {
            return null;
        }

        $this->applyStatusResponse($order, $statusResponse);

        return $statusResponse;
    }

    /**
     * Terapkan payload status transaksi Midtrans (dari webhook maupun polling)
     * secara atomik dan idempoten.
     *
     * @param  array<string, mixed>  $statusResponse
     * @return bool True jika payment row sudah ada sebelumnya (update), false jika baru dibuat.
     */
    public function applyStatusResponse(Order $order, array $statusResponse): bool
    {
        $transactionStatus = (string) ($statusResponse['transaction_status'] ?? '');
        $paymentType = (string) ($statusResponse['payment_type'] ?? '');
        $fraudStatus = (string) ($statusResponse['fraud_status'] ?? '');
        $transactionId = $statusResponse['transaction_id'] ?? $order->midtrans_transaction_id;

        $bank = $this->extractBank($statusResponse, $paymentType);
        $vaNumber = $this->extractVaNumber($statusResponse);

        $paymentAttributes = [
            'payment_type' => $paymentType !== '' ? $paymentType : null,
            'bank' => $bank,
            'va_number' => $vaNumber,
            'gross_amount' => $statusResponse['gross_amount'] ?? $order->total,
            'status' => $transactionStatus !== '' ? $transactionStatus : 'pending',
            'raw_response' => $statusResponse,
        ];

        $alreadyExisted = false;
        $justBecamePaid = false;
        $justBecameFailed = false;

        $runSync = function () use (
            $order,
            $transactionStatus,
            $paymentType,
            $fraudStatus,
            $transactionId,
            $paymentAttributes,
            &$alreadyExisted,
            &$justBecamePaid,
            &$justBecameFailed,
        ) {
            $lockedOrder = Order::whereKey($order->id)->lockForUpdate()->first();

            if (! $lockedOrder) {
                return;
            }

            if ($transactionId) {
                $existingPayment = $lockedOrder->payments()
                    ->where('midtrans_transaction_id', $transactionId)
                    ->first();

                if ($existingPayment) {
                    $alreadyExisted = true;
                    $existingPayment->update($paymentAttributes);
                } else {
                    $lockedOrder->payments()->create([
                        'midtrans_transaction_id' => $transactionId,
                        ...$paymentAttributes,
                    ]);
                }
            } else {
                $lockedOrder->payments()->create([
                    'midtrans_transaction_id' => null,
                    ...$paymentAttributes,
                ]);
            }

            $isSettled = $transactionStatus === 'settlement'
                || ($transactionStatus === 'capture' && ($fraudStatus === 'accept' || $fraudStatus === ''));

            $isFailed = in_array($transactionStatus, ['deny', 'cancel', 'expire'], true);

            if ($isSettled) {
                $wasPaid = $lockedOrder->payment_status === 'paid';
                $updates = [];

                if (! $wasPaid) {
                    $updates['payment_status'] = 'paid';
                }

                if ($lockedOrder->status === 'pending') {
                    $updates['status'] = 'confirmed';
                }

                if ($paymentType !== '') {
                    $updates['payment_method'] = $paymentType;
                }

                if ($transactionId && $lockedOrder->midtrans_transaction_id !== $transactionId) {
                    $updates['midtrans_transaction_id'] = $transactionId;
                }

                if ($updates !== []) {
                    $lockedOrder->update($updates);
                }

                if (! $wasPaid) {
                    $justBecamePaid = true;
                }
            } elseif ($isFailed) {
                if ($lockedOrder->payment_status !== 'paid') {
                    $wasFailed = $lockedOrder->payment_status === 'failed';

                    $lockedOrder->restoreStock();

                    $updates = [
                        'payment_status' => 'failed',
                        'status' => 'cancelled',
                    ];

                    if ($paymentType !== '') {
                        $updates['payment_method'] = $paymentType;
                    }

                    $lockedOrder->update($updates);

                    if (! $wasFailed) {
                        $justBecameFailed = true;
                    }
                }
            } elseif ($transactionStatus === 'pending') {
                if ($lockedOrder->payment_status === 'unpaid') {
                    $updates = ['payment_status' => 'pending'];
                    if ($paymentType !== '') {
                        $updates['payment_method'] = $paymentType;
                    }
                    $lockedOrder->update($updates);
                }
            }
        };

        try {
            DB::transaction($runSync);
        } catch (QueryException $e) {
            // Unique index payments_midtrans_transaction_id_unique menangkap race
            // antar dua request bersamaan (webhook + polling atau retry paralel).
            if ($e->getCode() !== '23000') {
                throw $e;
            }

            $alreadyExisted = true;
            DB::transaction($runSync);
        }

        $order->refresh();

        if ($justBecamePaid) {
            $this->notifyPaid($order);
        }

        // Pastikan PPOB tetap terproses otomatis meski order sudah ditandai paid sebelumnya
        // tetapi job belum sempat berjalan (digiflazz_status masih null).
        if ($order->isPendingDigiflazz()) {
            ProcessPpobOrderAfterPayment::dispatch($order);
        }

        if ($justBecameFailed) {
            $this->notifyFailed($order);
        }

        return $alreadyExisted;
    }

    /**
     * Ekstrak data tampilan pembayaran (QRIS / VA / Mandiri Bill) dari response Midtrans
     * atau riwayat payment terakhir agar tidak hilang setelah refresh / polling.
     *
     * @param  array<string, mixed>|null  $statusResponse
     * @return array<string, mixed>|null
     */
    public function extractPendingPaymentDisplay(Order $order, ?array $statusResponse = null): ?array
    {
        if (! in_array($order->payment_status, ['unpaid', 'pending'], true)) {
            return null;
        }

        $raw = $statusResponse;

        if (! $raw) {
            $latestPayment = $order->payments()->latest('id')->first();
            if ($latestPayment && is_array($latestPayment->raw_response)) {
                $raw = $latestPayment->raw_response;
            }
        }

        if (! $raw) {
            return null;
        }

        $paymentType = (string) ($raw['payment_type'] ?? '');
        $transactionId = $raw['transaction_id'] ?? $order->midtrans_transaction_id;

        if ($paymentType === 'qris' || isset($raw['actions'])) {
            foreach ($raw['actions'] ?? [] as $action) {
                if (($action['name'] ?? null) === 'generate-qr-code' && ! empty($action['url'])) {
                    return [
                        'type' => 'qris',
                        'qr_url' => $action['url'],
                        'transaction_id' => $transactionId,
                    ];
                }
            }
        }

        $vaNumber = $this->extractVaNumber($raw);
        if ($vaNumber) {
            return [
                'type' => 'bank_transfer',
                'bank' => $this->extractBank($raw, $paymentType),
                'va_number' => $vaNumber,
                'biller_code' => $raw['biller_code'] ?? null,
                'transaction_id' => $transactionId,
            ];
        }

        return null;
    }

    /**
     * @param  array<string, mixed>  $statusResponse
     */
    private function extractBank(array $statusResponse, string $paymentType): ?string
    {
        if (! empty($statusResponse['bank'])) {
            return (string) $statusResponse['bank'];
        }

        if (! empty($statusResponse['va_numbers'][0]['bank'])) {
            return (string) $statusResponse['va_numbers'][0]['bank'];
        }

        if (! empty($statusResponse['permata_va_number'])) {
            return 'permata';
        }

        if ($paymentType === 'echannel' || ! empty($statusResponse['biller_code'])) {
            return 'mandiri';
        }

        return null;
    }

    /**
     * @param  array<string, mixed>  $statusResponse
     */
    private function extractVaNumber(array $statusResponse): ?string
    {
        return $statusResponse['va_numbers'][0]['va_number']
            ?? $statusResponse['permata_va_number']
            ?? $statusResponse['bill_key']
            ?? $statusResponse['payment_code']
            ?? null;
    }

    private function notifyPaid(Order $order): void
    {
        $customer = $order->user;

        if (! $customer) {
            return;
        }

        try {
            $customer->notify(new NewOrder($order, 'paid'));

            NewNotification::dispatch(
                $customer->id,
                [
                    'id' => (string) $customer->notifications()->latest()->first()?->id,
                    'type' => 'NewOrder',
                    'data' => [
                        'order_number' => $order->order_number,
                        'total' => $order->total,
                        'event' => 'paid',
                        'message' => "Pembayaran diterima: {$order->order_number}",
                    ],
                    'created_at' => 'Baru saja',
                ],
                $customer->unreadNotifications()->count(),
            );
        } catch (\Throwable $e) {
            Log::warning('Gagal mengirim notifikasi pembayaran diterima', [
                'order' => $order->order_number,
                'error' => $e->getMessage(),
            ]);
        }
    }

    private function notifyFailed(Order $order): void
    {
        $customer = $order->user;

        if (! $customer) {
            return;
        }

        try {
            $customer->notify(new NewOrder($order, 'cancelled'));
        } catch (\Throwable $e) {
            Log::warning('Gagal mengirim notifikasi pembayaran dibatalkan', [
                'order' => $order->order_number,
                'error' => $e->getMessage(),
            ]);
        }
    }
}
