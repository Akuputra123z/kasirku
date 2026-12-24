<?php

namespace App\Services;

use App\Models\PpobWalletLedger;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use RuntimeException;

class PpobWalletService
{
    public function __construct(
        private MidtransService $midtrans,
    ) {}

    /**
     * Platform margin (Rp) earned by Mejakas on every PPOB transaction.
     * Supports tiered pricing (Pro/subscribed stores get lower margin).
     */
    public function platformMarginForTenant(?Tenant $tenant): float
    {
        $freeMargin = (float) config('digiflazz.platform_margin_free', 400);
        $proMargin = (float) config('digiflazz.platform_margin_pro', 200);

        if (! $tenant) {
            return $freeMargin;
        }

        // Check if tenant has an active paid subscription
        if (method_exists($tenant, 'hasActiveSubscription') && $tenant->hasActiveSubscription()) {
            return $proMargin;
        }

        return $freeMargin;
    }

    /**
     * Hitung harga jual B2C (pembeli marketplace) dengan gross-up MDR QRIS
     * agar platform Mejakas selalu mendapat profit bersih minimal sebesar
     * buyer_service_fee pada nominal kecil maupun besar (anti-rugi MDR).
     *
     * @return array{buyer_price: int, estimated_mdr: int, platform_net_margin: int, gross_markup: int}
     */
    public function calculateBuyerPricing(float $sellerPrice): array
    {
        $serviceFee = max(0, (int) config('digiflazz.buyer_service_fee', 1500));
        $mdrPercent = max(0.0, min(10.0, (float) config('digiflazz.buyer_qris_mdr_percent', 0.7)));
        $mdrRate = $mdrPercent / 100.0;

        $rawTotal = ($sellerPrice + $serviceFee) / max(0.01, 1.0 - $mdrRate);
        // Bulatkan ke atas ke kelipatan Rp 100 agar harga rapi dan MDR selalu tertutup.
        $buyerPrice = (int) (ceil($rawTotal / 100) * 100);
        $estimatedMdr = (int) round($buyerPrice * $mdrRate);
        $grossMarkup = max(0, $buyerPrice - (int) round($sellerPrice));
        $platformNetMargin = max(0, $grossMarkup - $estimatedMdr);

        return [
            'buyer_price' => $buyerPrice,
            'estimated_mdr' => $estimatedMdr,
            'platform_net_margin' => $platformNetMargin,
            'gross_markup' => $grossMarkup,
        ];
    }

    /**
     * Hitung harga jual kasir toko (B2B) dengan pembulatan ke atas (default kelipatan Rp 500)
     * agar kembalian kasir selalu bulat dan selisih pembulatan masuk sebagai profit toko.
     *
     * @return array{selling_price: float, effective_markup: float}
     */
    public function calculateStoreSellingPrice(float $storeCost, int $markupAmount, int $roundStep = 500): array
    {
        $raw = $storeCost + max(0, $markupAmount);
        $step = in_array($roundStep, [500, 1000], true) ? $roundStep : 0;

        $sellingPrice = $step > 0
            ? (float) (ceil($raw / $step) * $step)
            : (float) round($raw);

        return [
            'selling_price' => $sellingPrice,
            'effective_markup' => max(0.0, $sellingPrice - $storeCost),
        ];
    }

    /**
     * Atomically deduct store PPOB balance with row-level lock & idempotency.
     *
     * @throws RuntimeException when balance is insufficient
     */
    public function debit(
        Tenant $tenant,
        float $amount,
        string $referenceCode,
        ?int $userId = null,
        ?int $orderId = null,
        ?string $notes = null,
    ): PpobWalletLedger {
        if ($amount <= 0) {
            throw new RuntimeException('Nominal pemotongan saldo tidak valid.');
        }

        return DB::transaction(function () use ($tenant, $amount, $referenceCode, $userId, $orderId, $notes) {
            $existing = PpobWalletLedger::where('reference_code', $referenceCode)->first();
            if ($existing) {
                return $existing;
            }

            /** @var Tenant $locked */
            $locked = Tenant::where('id', $tenant->id)->lockForUpdate()->firstOrFail();
            $before = (float) ($locked->ppob_balance ?? 0);

            if ($before < $amount) {
                throw new RuntimeException(
                    'Saldo Dompet PPOB toko tidak mencukupi (tersedia Rp '.number_format($before, 0, ',', '.').', butuh Rp '.number_format($amount, 0, ',', '.').'). Silakan isi saldo terlebih dahulu.'
                );
            }

            $after = round($before - $amount, 2);
            $locked->forceFill(['ppob_balance' => $after])->save();

            return PpobWalletLedger::create([
                'tenant_id' => $locked->id,
                'user_id' => $userId,
                'order_id' => $orderId,
                'type' => 'debit',
                'amount' => $amount,
                'balance_before' => $before,
                'balance_after' => $after,
                'reference_code' => $referenceCode,
                'status' => 'completed',
                'notes' => $notes,
            ]);
        });
    }

    /**
     * Atomically refund store PPOB balance with strict idempotency (cannot double-refund).
     */
    public function refund(
        Tenant $tenant,
        float $amount,
        string $referenceCode,
        ?int $userId = null,
        ?int $orderId = null,
        ?string $notes = null,
    ): PpobWalletLedger {
        return DB::transaction(function () use ($tenant, $amount, $referenceCode, $userId, $orderId, $notes) {
            $existing = PpobWalletLedger::where('reference_code', $referenceCode)->first();
            if ($existing) {
                return $existing;
            }

            /** @var Tenant $locked */
            $locked = Tenant::where('id', $tenant->id)->lockForUpdate()->firstOrFail();
            $before = (float) ($locked->ppob_balance ?? 0);
            $after = round($before + $amount, 2);

            $locked->forceFill(['ppob_balance' => $after])->save();

            return PpobWalletLedger::create([
                'tenant_id' => $locked->id,
                'user_id' => $userId,
                'order_id' => $orderId,
                'type' => 'refund',
                'amount' => $amount,
                'balance_before' => $before,
                'balance_after' => $after,
                'reference_code' => $referenceCode,
                'status' => 'completed',
                'notes' => $notes,
            ]);
        });
    }

    /**
     * Create a pending Midtrans top-up (QRIS or Virtual Account) for a store's PPOB wallet.
     */
    public function createTopUp(
        Tenant $tenant,
        User $user,
        float $amount,
        string $paymentMethod = 'qris',
        string $bank = 'bca',
    ): PpobWalletLedger {
        $orderId = 'TOPUP-'.$tenant->id.'-'.now()->format('YmdHis').'-'.strtoupper(substr(bin2hex(random_bytes(3)), 0, 6));
        $customerDetails = [
            'first_name' => $tenant->name,
            'email' => $user->email,
            'phone' => $tenant->phone ?: '08000000000',
        ];
        $itemDetails = [[
            'id' => 'PPOB-TOPUP',
            'price' => (int) round($amount),
            'quantity' => 1,
            'name' => 'Isi Saldo PPOB Mejakas',
        ]];

        $response = $paymentMethod === 'qris'
            ? $this->midtrans->chargeSubscriptionQris(
                orderId: $orderId,
                amount: (int) round($amount),
                customerName: $tenant->name,
                customerEmail: $user->email,
            )
            : $this->midtrans->chargeSubscriptionBankTransfer(
                orderId: $orderId,
                amount: (int) round($amount),
                customerName: $tenant->name,
                customerEmail: $user->email,
                bank: $bank,
            );

        $coreSuccess = is_array($response)
            && in_array((string) ($response['status_code'] ?? ''), ['200', '201'], true);

        $qrUrl = null;
        $vaNumber = null;
        $vaBank = null;
        $redirectUrl = null;
        $snapToken = null;
        $labelMethod = $paymentMethod === 'qris' ? 'QRIS' : strtoupper($bank).' VA';

        if ($coreSuccess) {
            if (! empty($response['actions']) && is_array($response['actions'])) {
                foreach ($response['actions'] as $action) {
                    if (($action['name'] ?? '') === 'generate-qr-code' && ! empty($action['url'])) {
                        $qrUrl = $action['url'];
                        break;
                    }
                }
            }

            $vaNumber = $response['va_numbers'][0]['va_number']
                ?? $response['permata_va_number']
                ?? $response['bill_key']
                ?? null;
            $vaBank = $response['va_numbers'][0]['bank']
                ?? ($paymentMethod === 'bank_transfer' ? $bank : null);
            $labelMethod = $paymentMethod === 'qris' ? 'QRIS' : strtoupper((string) $vaBank).' VA';
        } else {
            // Fallback otomatis ke Midtrans Snap jika channel Core API QRIS/VA belum aktif (status_code 402).
            $snap = $this->midtrans->createSnapTopUp(
                orderId: $orderId,
                amount: (int) round($amount),
                customerDetails: $customerDetails,
                itemDetails: $itemDetails,
                finishRedirectUrl: url('/store-ppob'),
            );

            if (! is_array($snap) || empty($snap['redirect_url'])) {
                throw new RuntimeException('Gagal membuat tagihan top-up ke Midtrans. Silakan coba lagi.');
            }

            $redirectUrl = $snap['redirect_url'];
            $snapToken = $snap['token'] ?? null;
            $labelMethod = 'Midtrans Snap';
        }

        $currentBalance = (float) ($tenant->ppob_balance ?? 0);

        return PpobWalletLedger::create([
            'tenant_id' => $tenant->id,
            'user_id' => $user->id,
            'type' => 'topup',
            'amount' => $amount,
            'balance_before' => $currentBalance,
            'balance_after' => $currentBalance,
            'reference_code' => 'topup:'.$orderId,
            'status' => 'pending',
            'payment_method' => $labelMethod,
            'midtrans_order_id' => $orderId,
            'midtrans_transaction_id' => $coreSuccess ? ($response['transaction_id'] ?? null) : null,
            'payment_payload' => [
                'qr_url' => $qrUrl,
                'qr_string' => $coreSuccess ? ($response['qr_string'] ?? null) : null,
                'va_number' => $vaNumber,
                'va_bank' => $vaBank,
                'bank' => $vaBank,
                'biller_code' => $coreSuccess ? ($response['biller_code'] ?? null) : null,
                'bill_key' => $coreSuccess ? ($response['bill_key'] ?? null) : null,
                'redirect_url' => $redirectUrl,
                'snap_token' => $snapToken,
                'expiry_time' => $coreSuccess ? ($response['expiry_time'] ?? null) : now()->addHours(24)->toIso8601String(),
            ],
            'notes' => 'Top-up Saldo PPOB via '.$labelMethod,
        ]);
    }

    /**
     * Atomically credit a pending top-up once Midtrans confirms settlement.
     * Strictly idempotent under concurrent webhook retries.
     */
    public function handleTopUpSuccess(string $midtransOrderId, ?string $midtransTransactionId = null): ?PpobWalletLedger
    {
        return DB::transaction(function () use ($midtransOrderId, $midtransTransactionId) {
            $ledger = PpobWalletLedger::where('midtrans_order_id', $midtransOrderId)
                ->where('type', 'topup')
                ->lockForUpdate()
                ->first();

            if (! $ledger) {
                return null;
            }

            if ($ledger->status === 'completed') {
                return $ledger;
            }

            /** @var Tenant $tenant */
            $tenant = Tenant::where('id', $ledger->tenant_id)->lockForUpdate()->firstOrFail();
            $before = (float) ($tenant->ppob_balance ?? 0);
            $after = round($before + (float) $ledger->amount, 2);

            $tenant->forceFill(['ppob_balance' => $after])->save();

            $ledger->update([
                'status' => 'completed',
                'balance_before' => $before,
                'balance_after' => $after,
                'midtrans_transaction_id' => $midtransTransactionId ?: $ledger->midtrans_transaction_id,
            ]);

            return $ledger->fresh();
        });
    }

    public function handleTopUpFailure(string $midtransOrderId, ?string $reason = null): ?PpobWalletLedger
    {
        return DB::transaction(function () use ($midtransOrderId, $reason) {
            $ledger = PpobWalletLedger::where('midtrans_order_id', $midtransOrderId)
                ->where('type', 'topup')
                ->lockForUpdate()
                ->first();

            if (! $ledger || $ledger->status !== 'pending') {
                return $ledger;
            }

            $ledger->update([
                'status' => 'failed',
                'notes' => $reason ? ($ledger->notes." ({$reason})") : $ledger->notes,
            ]);

            return $ledger->fresh();
        });
    }

    public function syncTopUpStatus(PpobWalletLedger $ledger): PpobWalletLedger
    {
        if ($ledger->status !== 'pending' || ! $ledger->midtrans_order_id) {
            return $ledger;
        }

        $statusResponse = $this->midtrans->getTransactionStatus($ledger->midtrans_order_id);
        if (! is_array($statusResponse)) {
            return $ledger;
        }

        $txStatus = (string) ($statusResponse['transaction_status'] ?? '');
        $fraudStatus = (string) ($statusResponse['fraud_status'] ?? '');

        if ($txStatus === 'settlement' || ($txStatus === 'capture' && ($fraudStatus === 'accept' || $fraudStatus === ''))) {
            return $this->handleTopUpSuccess(
                $ledger->midtrans_order_id,
                $statusResponse['transaction_id'] ?? null,
            ) ?? $ledger;
        }

        if (in_array($txStatus, ['deny', 'cancel', 'expire'], true)) {
            return $this->handleTopUpFailure($ledger->midtrans_order_id, $txStatus) ?? $ledger;
        }

        return $ledger;
    }
}
