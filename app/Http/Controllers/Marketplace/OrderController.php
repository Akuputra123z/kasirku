<?php

namespace App\Http\Controllers\Marketplace;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Services\MidtransService;
use App\Services\OrderPaymentSyncService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Inertia\Inertia;

class OrderController extends Controller
{
    public function show(Order $order, OrderPaymentSyncService $paymentSync)
    {
        if ($order->user_id !== Auth::id()) {
            abort(403);
        }

        $statusResponse = null;

        if (in_array($order->payment_status, ['unpaid', 'pending'], true) && ($order->midtrans_transaction_id || $order->midtrans_order_id)) {
            $statusResponse = $paymentSync->syncOrder($order);
        }

        $order->load(['items', 'tenant:id,slug,name,logo,phone,address,city', 'payments', 'review']);

        $pendingPayment = null;

        if (in_array($order->payment_status, ['unpaid', 'pending'], true)) {
            $qrisQrUrl = session()->get('qris_qr_url');
            $qrisTransactionId = session()->get('qris_transaction_id');
            $vaNumber = session()->get('va_number');
            $vaBank = session()->get('va_bank');
            $billerCode = session()->get('biller_code');

            if ($qrisQrUrl) {
                $pendingPayment = [
                    'type' => 'qris',
                    'qr_url' => $qrisQrUrl,
                    'transaction_id' => $qrisTransactionId,
                ];
            } elseif ($vaNumber) {
                $pendingPayment = [
                    'type' => 'bank_transfer',
                    'bank' => $vaBank,
                    'va_number' => $vaNumber,
                    'biller_code' => $billerCode,
                    'transaction_id' => session()->get('midtrans_transaction_id'),
                ];
            } else {
                $pendingPayment = $paymentSync->extractPendingPaymentDisplay($order, $statusResponse);
            }
        }

        return Inertia::render('marketplace/order-detail', [
            'order' => [
                'id' => $order->id,
                'order_number' => $order->order_number,
                'status' => $order->status,
                'subtotal' => $order->subtotal,
                'shipping_cost' => $order->shipping_cost,
                'total' => $order->total,
                'type' => $order->type,
                'ppob_category' => $order->ppob_category,
                'payment_status' => $order->payment_status,
                'payment_method' => $order->payment_method,
                'has_midtrans_payment' => (bool) ($order->midtrans_transaction_id || $order->midtrans_order_id),
                'midtrans_redirect_url' => $order->midtrans_redirect_url,
                'customer_phone' => $order->customer_phone,
                'ppob_buyer_sku_code' => $order->ppob_buyer_sku_code,
                'ppob_customer_name' => $order->ppob_customer_name,
                'digiflazz_status' => $order->digiflazz_status,
                'digiflazz_sn' => $order->digiflazz_sn,
                'digiflazz_message' => $order->digiflazz_message,
                'shipping_courier' => $order->shipping_courier,
                'shipping_service' => $order->shipping_service,
                'shipping_address' => $order->shipping_address,
                'recipient_name' => $order->recipient_name,
                'recipient_phone' => $order->recipient_phone,
                'notes' => $order->notes,
                'created_at' => $order->created_at->format('d M Y H:i'),
                'created_timestamp' => $order->created_at->timestamp,
                'items' => $order->items->map(fn ($i) => [
                    'id' => $i->id,
                    'product_name' => $i->product_name,
                    'variant_name' => $i->variant_name,
                    'quantity' => $i->quantity,
                    'price' => $i->price,
                    'subtotal' => $i->subtotal,
                ]),
                'store' => [
                    'name' => $order->tenant->name,
                    'slug' => $order->tenant->slug,
                    'phone' => $order->tenant->phone,
                    'address' => $order->tenant->address,
                    'city' => $order->tenant->city,
                ],
                'has_review' => $order->review()->exists(),
                'review' => $order->review ? [
                    'rating' => $order->review->rating,
                    'review' => $order->review->review,
                    'created_at' => $order->review->created_at->format('d M Y'),
                ] : null,
                'payments' => $order->payments->map(fn ($p) => [
                    'payment_type' => $p->payment_type,
                    'bank' => $p->bank,
                    'va_number' => $p->va_number,
                    'midtrans_transaction_id' => $p->midtrans_transaction_id,
                    'status' => $p->status,
                    'gross_amount' => $p->gross_amount,
                    'created_at' => $p->created_at->format('d M Y H:i'),
                ]),
            ],
            'clientKey' => config('midtrans.client_key'),
            'isSandbox' => ! config('midtrans.is_production', false),
            'pendingPayment' => $pendingPayment,
        ]);
    }

    public function payment(Order $order)
    {
        if ($order->user_id !== Auth::id()) {
            abort(403);
        }

        $paymentMethods = [
            [
                'id' => 'qris',
                'name' => 'QRIS',
                'description' => 'Bayar pakai QRIS via aplikasi bank / e-wallet',
                'icon' => 'qris',
            ],
            [
                'id' => 'bca_va',
                'name' => 'BCA Virtual Account',
                'description' => 'Transfer ke nomor Virtual Account BCA',
                'icon' => 'bca',
            ],
            [
                'id' => 'bni_va',
                'name' => 'BNI Virtual Account',
                'description' => 'Transfer ke nomor Virtual Account BNI',
                'icon' => 'bni',
            ],
            [
                'id' => 'bri_va',
                'name' => 'BRI Virtual Account',
                'description' => 'Transfer ke nomor Virtual Account BRI',
                'icon' => 'bri',
            ],
            [
                'id' => 'mandiri_va',
                'name' => 'Mandiri Bill Payment',
                'description' => 'Bayar via Mandiri Bill Payment',
                'icon' => 'mandiri',
            ],
        ];

        return Inertia::render('marketplace/payment-selection', [
            'order' => [
                'id' => $order->id,
                'order_number' => $order->order_number,
                'total' => $order->total,
                'payment_status' => $order->payment_status,
            ],
            'paymentMethods' => $paymentMethods,
        ]);
    }

    public function pay(Request $request, Order $order, MidtransService $midtrans, OrderPaymentSyncService $paymentSync)
    {
        if ($order->user_id !== Auth::id()) {
            abort(403);
        }

        if (! in_array($order->payment_status, ['unpaid', 'pending'], true)) {
            return redirect()->route('marketplace.orders.show', $order)
                ->with('info', 'Pesanan ini sudah diproses.');
        }

        $this->syncPendingOrders($paymentSync, Auth::id());

        $order->refresh();

        if ($order->payment_status === 'paid') {
            return redirect()->route('marketplace.orders.show', $order)
                ->with('success', 'Pembayaran sudah dikonfirmasi.');
        }

        $paymentMethod = $request->input('payment_method', 'qris');

        if ($paymentMethod === 'qris') {
            $qrisOrderId = $order->order_number.'-Q-'.now()->format('His');
            $response = $midtrans->chargeQris($order, $qrisOrderId);

            if ($response && in_array($response['status_code'] ?? '', ['201', '200'])) {
                $transactionId = $response['transaction_id'] ?? null;
                $qrUrl = null;

                if (isset($response['actions'])) {
                    foreach ($response['actions'] as $action) {
                        if ($action['name'] === 'generate-qr-code') {
                            $qrUrl = $action['url'];
                            break;
                        }
                    }
                }

                $order->update([
                    'midtrans_order_id' => $qrisOrderId,
                    'midtrans_transaction_id' => $transactionId,
                ]);

                $paymentSync->applyStatusResponse($order, $response);

                session()->flash('qris_qr_url', $qrUrl);
                session()->flash('qris_transaction_id', $transactionId);

                return redirect()->route('marketplace.orders.show', $order);
            }

            // Fallback otomatis ke Midtrans Snap jika channel Core API QRIS belum aktif (status_code 402)
            return $this->fallbackToSnap($order, $midtrans, 'Gagal membuat pembayaran QRIS. Silakan coba lagi.');
        }

        $bankMap = [
            'bca_va' => 'bca',
            'bni_va' => 'bni',
            'bri_va' => 'bri',
            'mandiri_va' => 'mandiri',
        ];

        $bank = $bankMap[$paymentMethod] ?? null;

        if (! $bank) {
            return redirect()->route('marketplace.orders.show', $order)
                ->with('error', 'Metode pembayaran tidak valid.');
        }

        $vaOrderId = $order->order_number.'-VA-'.now()->format('His');
        $response = $midtrans->chargeBankTransfer($order, $bank, $vaOrderId);

        if ($response && in_array($response['status_code'] ?? '', ['201', '200'])) {
            $transactionId = $response['transaction_id'] ?? null;
            $vaNumber = $response['va_numbers'][0]['va_number'] ?? ($response['bill_key'] ?? null);
            $billerCode = $response['biller_code'] ?? null;

            $order->update([
                'midtrans_order_id' => $vaOrderId,
                'midtrans_transaction_id' => $transactionId,
            ]);

            $paymentSync->applyStatusResponse($order, $response);

            session()->flash('va_number', $vaNumber);
            session()->flash('va_bank', $bank);
            session()->flash('biller_code', $billerCode);
            session()->flash('midtrans_transaction_id', $transactionId);

            return redirect()->route('marketplace.orders.show', $order);
        }

        // Fallback otomatis ke Midtrans Snap jika channel Core API VA belum aktif (status_code 402)
        return $this->fallbackToSnap($order, $midtrans, 'Gagal membuat pembayaran. Silakan coba lagi.');
    }

    private function fallbackToSnap(Order $order, MidtransService $midtrans, string $errorMessage)
    {
        $snapOrderId = $order->order_number.'-S-'.now()->format('His');
        $user = Auth::user();
        $snap = $midtrans->createSnapTransaction(
            order: $order,
            customerDetails: [
                'first_name' => mb_substr($order->recipient_name ?: ($user?->name ?? 'Pelanggan'), 0, 20),
                'email' => $user?->email ?? ($order->order_number.'@mejakas.com'),
                'phone' => preg_replace('/[^\d+]/', '', (string) ($user?->phone ?: $order->customer_phone ?: '08123456789')),
            ],
            finishRedirectUrl: route('marketplace.orders.show', $order),
            snapOrderId: $snapOrderId,
        );

        if ($snap && ! empty($snap['redirect_url'])) {
            $order->update([
                'midtrans_order_id' => $snapOrderId,
                'midtrans_redirect_url' => $snap['redirect_url'],
            ]);

            return Inertia::location($snap['redirect_url']);
        }

        return redirect()->route('marketplace.orders.show', $order)
            ->with('error', $errorMessage);
    }

    public function cancel(Order $order, MidtransService $midtrans)
    {
        if ($order->user_id !== Auth::id()) {
            abort(403);
        }

        if (! in_array($order->payment_status, ['unpaid', 'pending'])) {
            return redirect()->route('marketplace.orders.show', $order)
                ->with('error', 'Pesanan ini tidak bisa dibatalkan.');
        }

        $activeMidtransId = $order->midtrans_order_id ?: $order->order_number;
        $statusResponse = $midtrans->getTransactionStatus($activeMidtransId);
        if ($statusResponse) {
            $midtransOrderId = $statusResponse['order_id'] ?? $activeMidtransId;
            $midtrans->cancelTransaction($midtransOrderId);
        }

        // Kembalikan stok yang terkunci di checkout.
        $order->restoreStock();

        $order->update([
            'status' => 'cancelled',
            'payment_status' => 'failed',
        ]);

        return redirect()->route('marketplace.orders.show', $order)
            ->with('success', 'Pesanan berhasil dibatalkan.');
    }

    private function syncPendingOrders(OrderPaymentSyncService $paymentSync, int $userId): void
    {
        $pendingOrders = Order::where('user_id', $userId)
            ->whereIn('payment_status', ['unpaid', 'pending'])
            ->where(function ($q) {
                $q->whereNotNull('midtrans_transaction_id')
                    ->orWhereNotNull('midtrans_order_id');
            })
            ->get();

        foreach ($pendingOrders as $order) {
            $paymentSync->syncOrder($order);
        }
    }
}
