<?php

namespace App\Http\Controllers\Webhook;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\Subscription;
use App\Services\BillingService;
use App\Services\MidtransService;
use App\Services\OrderPaymentSyncService;
use App\Services\PpobWalletService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

class MidtransController extends Controller
{
    public function notification(
        Request $request,
        MidtransService $midtrans,
        BillingService $billing,
        OrderPaymentSyncService $paymentSync,
        PpobWalletService $ppobWallet,
    ) {
        $payload = $request->all();
        $orderId = $payload['order_id'] ?? null;

        if (! $orderId) {
            // Midtrans Recurring Payment / Account Linking notifications (dan tombol Test-nya)
            // tidak mengirim `order_id`, melainkan field seperti `id`, `account_id`, `subscription_id`, atau `status`.
            if (! empty($payload) && (
                isset($payload['account_id'])
                || isset($payload['account_status'])
                || isset($payload['subscription_id'])
                || isset($payload['schedule'])
                || (isset($payload['id']) && isset($payload['status']))
                || isset($payload['event_name'])
                || isset($payload['signature_key'])
            )) {
                Log::info('Midtrans webhook: recurring/linking notification diterima', [
                    'keys' => array_keys($payload),
                ]);

                return response()->json(['message' => 'OK']);
            }

            Log::warning('Midtrans webhook: payload tanpa order_id', [
                'keys' => array_keys($payload),
            ]);

            return response()->json(['message' => 'Invalid payload'], 400);
        }

        // Midtrans Dashboard "Test Notification" (baik Production maupun Sandbox)
        // mengirim order_id berawalan `payment_notif_test_`. Tidak ada mutasi DB.
        if (str_starts_with($orderId, 'payment_notif_test_') && $midtrans->verifyMerchant($payload)) {
            Log::info('Midtrans webhook: test notification diterima', [
                'order_id' => $orderId,
                'signature_valid' => $midtrans->verifyWebhookSignature($payload),
            ]);

            return response()->json(['message' => 'OK']);
        }

        if (! $midtrans->verifyWebhookSignature($payload) || ! $midtrans->verifyMerchant($payload)) {
            Log::warning('Midtrans webhook: signature atau merchant_id tidak valid', [
                'order_id' => $orderId,
                'merchant_id_received' => $payload['merchant_id'] ?? null,
                'signature_valid' => $midtrans->verifyWebhookSignature($payload),
                'merchant_valid' => $midtrans->verifyMerchant($payload),
            ]);

            return response()->json(['message' => 'Invalid signature'], 401);
        }

        if (str_starts_with($orderId, 'SUB-')) {
            $subscription = Subscription::where('midtrans_order_id', $orderId)->first();

            if (! $subscription) {
                Log::warning('Midtrans webhook: subscription tidak ditemukan', ['order_id' => $orderId]);

                return response()->json(['message' => 'Subscription not found'], 404);
            }

            $statusResponse = $midtrans->getTransactionStatus($orderId);

            if (! $statusResponse) {
                Log::error('Midtrans webhook: gagal ambil status subscription', ['order_id' => $orderId]);

                return response()->json(['message' => 'Failed to get status'], 500);
            }

            $transactionStatus = (string) ($statusResponse['transaction_status'] ?? '');
            $fraudStatus = (string) ($statusResponse['fraud_status'] ?? '');

            if ($transactionStatus === 'settlement' || ($transactionStatus === 'capture' && ($fraudStatus === 'accept' || $fraudStatus === ''))) {
                $billing->handlePaymentSuccess(
                    $orderId,
                    $statusResponse['transaction_id'] ?? null,
                    $statusResponse,
                );
            } elseif (in_array($transactionStatus, ['deny', 'cancel', 'expire'], true)) {
                $billing->handlePaymentFailure($orderId, $transactionStatus, $statusResponse);
            }

            Log::info('Midtrans webhook: subscription diproses', [
                'order_id' => $orderId,
                'transaction_status' => $transactionStatus,
            ]);

            return response()->json(['message' => 'OK']);
        }

        if (str_starts_with($orderId, 'TOPUP-')) {
            $statusResponse = $midtrans->getTransactionStatus($orderId);

            if (! $statusResponse) {
                Log::error('Midtrans webhook: gagal ambil status top-up PPOB', ['order_id' => $orderId]);

                return response()->json(['message' => 'Failed to get status'], 500);
            }

            $transactionStatus = (string) ($statusResponse['transaction_status'] ?? '');
            $fraudStatus = (string) ($statusResponse['fraud_status'] ?? '');

            if ($transactionStatus === 'settlement' || ($transactionStatus === 'capture' && ($fraudStatus === 'accept' || $fraudStatus === ''))) {
                $ppobWallet->handleTopUpSuccess($orderId, $statusResponse['transaction_id'] ?? null);
            } elseif (in_array($transactionStatus, ['deny', 'cancel', 'expire'], true)) {
                $ppobWallet->handleTopUpFailure($orderId, $transactionStatus);
            }

            Log::info('Midtrans webhook: top-up PPOB diproses', [
                'order_id' => $orderId,
                'transaction_status' => $transactionStatus,
            ]);

            return response()->json(['message' => 'OK']);
        }

        $order = $this->resolveOrder($orderId);

        if (! $order) {
            Log::warning('Midtrans webhook: order tidak ditemukan', ['order_id' => $orderId]);

            return response()->json(['message' => 'Order not found'], 404);
        }

        $statusResponse = $midtrans->getTransactionStatus($orderId);

        if (! $statusResponse) {
            Log::error('Midtrans webhook: gagal ambil status order', ['order_id' => $orderId]);

            return response()->json(['message' => 'Failed to get status'], 500);
        }

        $alreadyProcessed = $paymentSync->applyStatusResponse($order, $statusResponse);

        Log::info('Midtrans webhook: order diproses', [
            'order_id' => $orderId,
            'order_number' => $order->order_number,
            'transaction_status' => $statusResponse['transaction_status'] ?? null,
            'payment_status' => $order->payment_status,
            'already_processed' => $alreadyProcessed,
        ]);

        return response()->json(['message' => $alreadyProcessed ? 'Already processed' : 'OK']);
    }

    /**
     * Webhook Midtrans untuk charge ulang memakai order_id ber-suffix
     * (mis. "{order_number}-Q-1030" untuk QRIS atau "-VA-" untuk VA),
     * sedangkan tabel orders menyimpan order_number dasar dan midtrans_order_id aktif.
     */
    protected function resolveOrder(string $orderId): ?Order
    {
        if ($order = Order::where('midtrans_order_id', $orderId)->first()) {
            return $order;
        }

        if ($order = Order::where('order_number', $orderId)->first()) {
            return $order;
        }

        foreach (['-Q-', '-VA-'] as $suffix) {
            if (str_contains($orderId, $suffix)) {
                $base = strstr($orderId, $suffix, true);

                if ($base && $order = Order::where('order_number', $base)->first()) {
                    return $order;
                }
            }
        }

        return null;
    }
}
