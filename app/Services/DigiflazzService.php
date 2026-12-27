<?php

namespace App\Services;

use App\Models\PpobProduct;
use App\Models\Tenant;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class DigiflazzService
{
    protected string $username;

    protected string $secretKey;

    protected string $baseUrl;

    protected bool $isDevelopment;

    protected ?string $plnInquirySku = null;

    public function __construct(
        ?string $username = null,
        ?string $secretKey = null,
        ?bool $isDevelopment = null,
        ?string $plnInquirySku = null,
    ) {
        $this->isDevelopment = $isDevelopment ?? (bool) config('digiflazz.is_development');
        $this->plnInquirySku = $plnInquirySku ?: (config('digiflazz.pln_inquiry_sku') ?: null);

        if ($username !== null && $secretKey !== null) {
            $this->username = $username;
            $this->secretKey = $secretKey;
        } elseif ($this->isDevelopment) {
            $this->username = (string) config('digiflazz.username', '');
            $this->secretKey = (string) config('digiflazz.secret_key', '');
        } else {
            $this->username = (string) (config('digiflazz.production.username') ?? config('digiflazz.username', ''));
            $this->secretKey = (string) (config('digiflazz.production.secret_key') ?? config('digiflazz.secret_key', ''));
        }
        $this->baseUrl = rtrim((string) config('digiflazz.base_url', 'https://api.digiflazz.com'), '/');
    }

    public static function forTenant(Tenant $tenant): ?self
    {
        $cfg = $tenant->settings['digiflazz'] ?? null;
        if (! is_array($cfg) || empty($cfg['username']) || empty($cfg['api_key_encrypted'])) {
            return null;
        }

        try {
            $apiKey = Crypt::decryptString((string) $cfg['api_key_encrypted']);
        } catch (\Throwable) {
            return null;
        }

        return new self(
            username: (string) $cfg['username'],
            secretKey: $apiKey,
            isDevelopment: (bool) ($cfg['is_development'] ?? true),
            plnInquirySku: ! empty($cfg['pln_inquiry_sku']) ? (string) $cfg['pln_inquiry_sku'] : null,
        );
    }

    public function checkBalance(): ?array
    {
        $sign = md5($this->username.$this->secretKey.'depo');

        $response = Http::timeout(15)
            ->connectTimeout(8)
            ->post($this->baseUrl.'/v1/cek-saldo', [
                'cmd' => 'deposit',
                'username' => $this->username,
                'sign' => $sign,
            ]);

        if ($response->successful()) {
            $data = $response->json('data');
            if (is_array($data)) {
                return $data;
            }
        }

        Log::warning('Digiflazz check-balance error', [
            'status' => $response->status(),
            'body' => $response->body(),
        ]);

        return null;
    }

    public function getPriceList(): ?array
    {
        $sign = md5($this->username.$this->secretKey.'pricelist');

        $response = Http::timeout(30)
            ->connectTimeout(10)
            ->post($this->baseUrl.'/v1/price-list', [
                'username' => $this->username,
                'sign' => $sign,
            ]);

        if ($response->successful()) {
            $data = $response->json('data');

            if (is_array($data) && array_is_list($data)) {
                return $data;
            }

            Log::warning('Digiflazz price-list response with no data', ['response' => $data]);

            return null;
        }

        Log::error('Digiflazz price-list error', [
            'status' => $response->status(),
            'body' => $response->body(),
        ]);

        return null;
    }

    /**
     * Ambil daftar produk Pascabayar (BPJS, PDAM, PLN Pascabayar, Internet/TV, Multifinance, PBB).
     */
    public function getPostpaidPriceList(): ?array
    {
        $sign = md5($this->username.$this->secretKey.'pricelist');

        $response = Http::timeout(30)
            ->connectTimeout(10)
            ->post($this->baseUrl.'/v1/price-list', [
                'cmd' => 'pasca',
                'username' => $this->username,
                'sign' => $sign,
            ]);

        if ($response->successful()) {
            $data = $response->json('data');
            if (is_array($data) && array_is_list($data)) {
                return $data;
            }
        }

        Log::warning('Digiflazz postpaid price-list unavailable', [
            'status' => $response->status(),
        ]);

        return null;
    }

    public function syncPriceList(): array
    {
        $products = $this->getPriceList();
        $synced = 0;
        $errors = 0;

        if (! $products || ! isset($products[0])) {
            Log::warning('Digiflazz sync: no valid product list', ['response' => $products]);

            return ['synced' => 0, 'errors' => 1];
        }

        foreach ($products as $item) {
            try {
                if (! isset($item['seller_product_status']) || ! $item['seller_product_status']) {
                    continue;
                }

                $markup = $this->getMarkupForCategory($item['category']);
                $sellerPrice = (int) $item['price'];
                $buyerPrice = $this->calculateBuyerPrice($sellerPrice, $markup);

                PpobProduct::updateOrCreate(
                    ['buyer_sku_code' => $item['buyer_sku_code']],
                    [
                        'product_name' => $item['product_name'],
                        'category' => $item['category'],
                        'brand' => $item['brand'],
                        'type' => $item['type'] ?? 'topup',
                        'seller_price' => $sellerPrice,
                        'buyer_price' => $buyerPrice,
                        'markup_type' => $markup['type'],
                        'markup_value' => $markup['value'],
                        'unlimited_stock' => $item['unlimited_stock'],
                        'stock' => $item['stock'],
                        'multi' => $item['multi'],
                        'start_cut_off' => $item['start_cut_off'] ?? null,
                        'end_cut_off' => $item['end_cut_off'] ?? null,
                        'description' => $item['desc'] ?? null,
                        'is_active' => $item['buyer_product_status'] && $item['seller_product_status'],
                        'synced_at' => now(),
                    ]
                );

                $synced++;
            } catch (\Exception $e) {
                Log::warning('Digiflazz sync product error', [
                    'sku' => $item['buyer_sku_code'] ?? 'unknown',
                    'error' => $e->getMessage(),
                ]);
                $errors++;
            }
        }

        // Sinkronisasi produk Pascabayar (BPJS, PDAM, PLN Pascabayar, Internet/TV, dll.)
        $postpaidProducts = $this->getPostpaidPriceList() ?? [];
        foreach ($postpaidProducts as $item) {
            try {
                if (empty($item['buyer_sku_code']) || empty($item['product_name'])) {
                    continue;
                }
                $buyerActive = (bool) ($item['buyer_product_status'] ?? true);
                $sellerActive = (bool) ($item['seller_product_status'] ?? true);
                if (! $sellerActive) {
                    continue;
                }

                $adminFee = (int) ($item['admin'] ?? 0);
                $category = (string) ($item['category'] ?? 'Pascabayar');
                $brand = (string) ($item['brand'] ?? $category);

                PpobProduct::updateOrCreate(
                    ['buyer_sku_code' => $item['buyer_sku_code']],
                    [
                        'product_name' => $item['product_name'],
                        'category' => $category,
                        'brand' => $brand,
                        'type' => 'bill',
                        'seller_price' => $adminFee,
                        'buyer_price' => $adminFee,
                        'markup_type' => 'fixed',
                        'markup_value' => 0,
                        'unlimited_stock' => true,
                        'stock' => 999,
                        'multi' => true,
                        'start_cut_off' => $item['start_cut_off'] ?? null,
                        'end_cut_off' => $item['end_cut_off'] ?? null,
                        'description' => $item['desc'] ?? null,
                        'is_active' => $buyerActive && $sellerActive,
                        'synced_at' => now(),
                    ]
                );

                $synced++;
            } catch (\Exception $e) {
                Log::warning('Digiflazz sync postpaid product error', [
                    'sku' => $item['buyer_sku_code'] ?? 'unknown',
                    'error' => $e->getMessage(),
                ]);
                $errors++;
            }
        }

        PpobProduct::where('synced_at', '<', now()->subHours(2))
            ->orWhereNull('synced_at')
            ->update(['is_active' => false]);

        return ['synced' => $synced, 'errors' => $errors];
    }

    public function inquiry(string $customerNo, string $category): ?array
    {
        $skuCode = $this->getInquirySkuCode($category);

        if (str_contains(strtolower($category), 'pln')) {
            // 1. Instant hit (< 50ms & Rp 0) dari cache 30 hari untuk nomor PLN yang pernah terverifikasi.
            $plnCacheKey = 'ppob:pln_inquiry:v1:'.$customerNo;
            $cachedPln = Cache::get($plnCacheKey);
            if (is_array($cachedPln) && ! empty($cachedPln['customer_name'])) {
                return $cachedPln;
            }

            $paidSku = $this->resolvePaidPlnInquirySku();
            $freeDown = (bool) Cache::get('digiflazz:free_pln_down', false);
            $freeData = null;

            // 2. Lewati endpoint gratis sementara (10 menit) jika sedang gangguan & SKU berbayar aktif.
            if (! $freeDown || $paidSku === null) {
                $sign = md5($this->username.$this->secretKey.$customerNo);

                $response = Http::timeout(8)
                    ->connectTimeout(5)
                    ->post($this->baseUrl.'/v1/inquiry-pln', [
                        'username' => $this->username,
                        'customer_no' => $customerNo,
                        'sign' => $sign,
                    ]);

                $freeData = $response->json('data');
                if ($response->successful() && is_array($freeData) && ($freeData['status'] ?? '') === 'Sukses') {
                    if (! empty($freeData['customer_name'] ?? $freeData['name'] ?? null)) {
                        Cache::put($plnCacheKey, $freeData, now()->addDays(30));
                    }

                    return $freeData;
                }

                // Tandai endpoint gratis sedang gangguan (rc 02 / 5xx) selama 10 menit agar tidak memperlambat cek berikutnya.
                $rc = (string) ($freeData['rc'] ?? '');
                if ($paidSku !== null && ($rc === '02' || ! $response->successful())) {
                    Cache::put('digiflazz:free_pln_down', true, now()->addMinutes(10));
                }
            }

            // 3. Fallback cepat ke Cek ID PLN Berbayar (mis. apicek).
            if ($paidSku !== null) {
                $paid = $this->inquiryPlnPaid($customerNo, $paidSku);
                if (is_array($paid)) {
                    if (($paid['status'] ?? '') === 'Sukses' && ! empty($paid['customer_name'])) {
                        Cache::put($plnCacheKey, $paid, now()->addDays(30));
                    }

                    return $paid;
                }
            }

            if (is_array($freeData)) {
                Log::warning('Digiflazz inquiry-pln not successful', [
                    'customer_no' => $customerNo,
                    'response' => $freeData,
                ]);

                return $freeData;
            }

            Log::error('Digiflazz inquiry-pln error', [
                'customer_no' => $customerNo,
            ]);

            return null;
        }

        $refId = 'CEK-'.now()->timestamp.'-'.rand(1000, 9999);
        $sign = md5($this->username.$this->secretKey.$refId);

        $response = Http::timeout(30)
            ->connectTimeout(10)
            ->post($this->baseUrl.'/v1/transaction', [
                'username' => $this->username,
                'buyer_sku_code' => $skuCode,
                'customer_no' => $customerNo,
                'ref_id' => $refId,
                'sign' => $sign,
                'commands' => 'inq-pasca',
            ]);

        if ($response->successful()) {
            return $response->json('data');
        }

        Log::error('Digiflazz inquiry error', [
            'customer_no' => $customerNo,
            'category' => $category,
            'sku' => $skuCode,
            'status' => $response->status(),
            'body' => $response->body(),
        ]);

        return null;
    }

    /**
     * Cek tagihan Pascabayar (BPJS, PDAM, PLN Pascabayar, Internet/TV, dll.)
     * menggunakan perintah `inq-pasca` dengan ref_id tertentu agar bisa dilanjutkan ke `pay-pasca`.
     */
    public function inquiryBill(string $customerNo, string $skuCode, string $refId): ?array
    {
        $sign = md5($this->username.$this->secretKey.$refId);

        $payload = [
            'commands' => 'inq-pasca',
            'username' => $this->username,
            'buyer_sku_code' => $skuCode,
            'customer_no' => $customerNo,
            'ref_id' => $refId,
            'sign' => $sign,
        ];
        if ($this->isDevelopment) {
            $payload['testing'] = true;
        }

        $response = Http::timeout(30)
            ->connectTimeout(10)
            ->post($this->baseUrl.'/v1/transaction', $payload);

        $data = $response->json('data');
        if ($response->successful() && is_array($data)) {
            return $data;
        }

        Log::error('Digiflazz inquiryBill error', [
            'customer_no' => $customerNo,
            'sku' => $skuCode,
            'ref_id' => $refId,
            'status' => $response->status(),
            'body' => $response->body(),
        ]);

        return is_array($data) ? $data : null;
    }

    /**
     * Bayar tagihan Pascabayar (`pay-pasca`) memakai ref_id yang sama dengan `inquiryBill`.
     */
    public function payBill(string $customerNo, string $skuCode, string $refId): ?array
    {
        $sign = md5($this->username.$this->secretKey.$refId);

        $payload = [
            'commands' => 'pay-pasca',
            'username' => $this->username,
            'buyer_sku_code' => $skuCode,
            'customer_no' => $customerNo,
            'ref_id' => $refId,
            'sign' => $sign,
        ];
        if ($this->isDevelopment) {
            $payload['testing'] = true;
        }

        $response = Http::timeout(30)
            ->connectTimeout(10)
            ->post($this->baseUrl.'/v1/transaction', $payload);

        $data = $response->json('data');
        if ($response->successful() && is_array($data)) {
            return $data;
        }

        Log::error('Digiflazz payBill error', [
            'customer_no' => $customerNo,
            'sku' => $skuCode,
            'ref_id' => $refId,
            'status' => $response->status(),
            'body' => $response->body(),
        ]);

        return is_array($data) ? $data : null;
    }

    protected function resolvePaidPlnInquirySku(): ?string
    {
        if ($this->plnInquirySku !== null && trim($this->plnInquirySku) !== '') {
            return trim($this->plnInquirySku);
        }

        $product = PpobProduct::active()
            ->where(function ($q) {
                $q->whereRaw('LOWER(buyer_sku_code) LIKE ?', ['%cekpln%'])
                    ->orWhereRaw('LOWER(buyer_sku_code) LIKE ?', ['%plncek%'])
                    ->orWhereRaw('LOWER(product_name) LIKE ?', ['%cek%pln%'])
                    ->orWhereRaw('LOWER(product_name) LIKE ?', ['%inquiry%pln%']);
            })
            ->orderBy('seller_price')
            ->first();

        return $product?->buyer_sku_code;
    }

    protected function inquiryPlnPaid(string $customerNo, string $sku): ?array
    {
        $refId = 'CEKPLN-'.now()->format('YmdHis').'-'.random_int(1000, 9999);
        $data = $this->topUp($customerNo, $sku, $refId);

        if (! is_array($data)) {
            return null;
        }

        // Polling progresif (600ms -> 800ms -> 1s -> 1.2s) agar respon tampil secepat mungkin.
        $pollDelaysMicros = [600000, 800000, 1000000, 1200000];
        $attempts = 0;
        while (strtolower((string) ($data['status'] ?? '')) === 'pending' && $attempts < count($pollDelaysMicros)) {
            usleep($pollDelaysMicros[$attempts]);
            $attempts++;
            $polled = $this->topUp($customerNo, $sku, $refId);
            if (is_array($polled)) {
                $data = $polled;
            }
        }

        if (strtolower((string) ($data['status'] ?? '')) === 'sukses' && ! empty($data['sn'])) {
            $sn = trim((string) $data['sn']);
            $parts = array_values(array_filter(array_map('trim', explode('/', $sn))));

            // Umumnya format SN Cek PLN Digiflazz: "IDPEL / NAMA / TARIF / DAYA" atau "NAMA / TARIF / DAYA"
            $name = null;
            $segmentPower = null;
            if (count($parts) >= 2) {
                if (preg_match('/^\d{10,}$/', $parts[0])) {
                    $name = $parts[1] ?? null;
                    $segmentPower = implode(' / ', array_slice($parts, 2));
                } else {
                    $name = $parts[0];
                    $segmentPower = implode(' / ', array_slice($parts, 1));
                }
            } else {
                $name = $sn;
            }

            return [
                'status' => 'Sukses',
                'customer_no' => $customerNo,
                'name' => $name,
                'customer_name' => $name,
                'segment_power' => $segmentPower ?: null,
                'sn' => $sn,
                'message' => $data['message'] ?? 'Cek ID PLN berbayar berhasil.',
                'paid_inquiry' => true,
            ];
        }

        return $data;
    }

    public function topUp(string $customerNo, string $buyerSkuCode, string $refId): ?array
    {
        $sign = md5($this->username.$this->secretKey.$refId);

        $payload = [
            'username' => $this->username,
            'buyer_sku_code' => $buyerSkuCode,
            'customer_no' => $customerNo,
            'ref_id' => $refId,
            'sign' => $sign,
        ];

        if ($this->isDevelopment) {
            $payload['testing'] = true;
        }

        $response = Http::timeout(30)
            ->connectTimeout(10)
            ->retry(2, 1000)
            ->post($this->baseUrl.'/v1/transaction', $payload);

        if ($response->successful()) {
            return $response->json('data');
        }

        Log::error('Digiflazz transaction error', [
            'customer_no' => $customerNo,
            'sku' => $buyerSkuCode,
            'ref_id' => $refId,
            'status' => $response->status(),
            'body' => $response->body(),
        ]);

        return null;
    }

    public function checkStatus(string $refId): ?array
    {
        $sign = md5($this->username.$this->secretKey.$refId);

        $response = Http::timeout(15)
            ->connectTimeout(5)
            ->post($this->baseUrl.'/v1/check-status', [
                'username' => $this->username,
                'ref_id' => $refId,
                'sign' => $sign,
            ]);

        if ($response->successful()) {
            return $response->json('data');
        }

        Log::warning('Digiflazz check-status error', [
            'ref_id' => $refId,
            'status' => $response->status(),
            'body' => $response->body(),
        ]);

        return null;
    }

    public function getCategories(): array
    {
        return PpobProduct::where('is_active', true)
            ->select('category')
            ->distinct()
            ->orderBy('category')
            ->pluck('category')
            ->toArray();
    }

    public function getBrands(string $category): array
    {
        return PpobProduct::where('is_active', true)
            ->where('category', $category)
            ->select('brand')
            ->distinct()
            ->orderBy('brand')
            ->pluck('brand')
            ->toArray();
    }

    protected function calculateBuyerPrice(int $sellerPrice, array $markup): int
    {
        if ($markup['type'] === 'fixed') {
            $price = $sellerPrice + (int) $markup['value'];
        } else {
            $price = $sellerPrice + (int) round($sellerPrice * $markup['value'] / 100);
        }

        return (int) (ceil($price / 100) * 100);
    }

    protected function getInquirySkuCode(string $category): string
    {
        return match (strtolower($category)) {
            'pln' => 'PLN',
            'bpjs' => 'BPJS',
            'pdam' => 'PDAM',
            'telkom' => 'TELKOM',
            'pbb' => 'PBB',
            'gas' => 'GAS',
            default => 'PLN',
        };
    }

    protected function getMarkupForCategory(string $category): array
    {
        $markups = config('digiflazz.markup', []);

        foreach ($markups as $cat => $markup) {
            if (strtolower($cat) === strtolower($category)) {
                return $markup;
            }
        }

        return config('digiflazz.default_markup', ['type' => 'percentage', 'value' => 2]);
    }
}
