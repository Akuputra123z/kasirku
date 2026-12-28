<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\PpobProduct;
use App\Models\PpobWalletLedger;
use App\Models\TenantUser;
use App\Services\DigiflazzService;
use App\Services\PpobWalletService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use RuntimeException;

class PpobController extends Controller
{
    public function __construct(
        private PpobWalletService $wallet,
    ) {}

    public function settings(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $tenant->refresh();
        $cfg = is_array($tenant->settings['digiflazz'] ?? null)
            ? $tenant->settings['digiflazz']
            : [];

        return response()->json([
            'configured' => true,
            'wallet_balance' => (float) ($tenant->ppob_balance ?? 0),
            'markup_amount' => (int) ($cfg['markup_amount'] ?? 1500),
            'round_step' => (int) ($cfg['round_step'] ?? 500),
            'platform_margin' => $this->wallet->platformMarginForTenant($tenant),
            'can_manage' => $this->isManager($request->user()->id, $tenant->id),
        ]);
    }

    public function updateSettings(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        if (! $this->isManager($request->user()->id, $tenant->id)) {
            return response()->json([
                'message' => 'Hanya pemilik atau admin toko yang dapat mengatur margin PPOB.',
            ], 403);
        }

        $validated = $request->validate([
            'markup_amount' => ['required', 'integer', 'min:0', 'max:500000'],
            'round_step' => ['nullable', 'integer', Rule::in([0, 500, 1000])],
        ]);

        $settings = is_array($tenant->settings) ? $tenant->settings : [];
        $settings['digiflazz'] = is_array($settings['digiflazz'] ?? null) ? $settings['digiflazz'] : [];
        $settings['digiflazz']['markup_amount'] = (int) $validated['markup_amount'];
        if (array_key_exists('round_step', $validated) && $validated['round_step'] !== null) {
            $settings['digiflazz']['round_step'] = (int) $validated['round_step'];
        } elseif (! isset($settings['digiflazz']['round_step'])) {
            $settings['digiflazz']['round_step'] = 500;
        }

        $tenant->update(['settings' => $settings]);
        $tenant->refresh();

        return response()->json([
            'message' => 'Pengaturan margin & pembulatan PPOB toko berhasil disimpan.',
            'markup_amount' => $settings['digiflazz']['markup_amount'],
            'round_step' => (int) ($settings['digiflazz']['round_step'] ?? 500),
            'wallet_balance' => (float) ($tenant->ppob_balance ?? 0),
        ]);
    }

    public function sync(Request $request): JsonResponse
    {
        $service = new DigiflazzService;
        $result = $service->syncPriceList();

        if (($result['synced'] ?? 0) === 0) {
            return response()->json([
                'message' => 'Gagal sinkronisasi daftar harga Digiflazz. Coba lagi dalam 1 menit.',
                'synced' => 0,
            ], 502);
        }

        Cache::forget('ppob:catalog:v2');
        Cache::forget('ppob:catalog:v3');
        Cache::forget('ppob:catalog:v4');
        Cache::forget('ppob:buyer:categories:v2');

        return response()->json([
            'message' => 'Berhasil menyinkronkan '.$result['synced'].' produk PPOB.',
            'synced' => $result['synced'],
        ]);
    }

    public function products(Request $request): JsonResponse
    {
        $tenant = tenant();
        $storeMarkup = (int) ($tenant?->settings['digiflazz']['markup_amount'] ?? 1500);
        $roundStep = (int) ($tenant?->settings['digiflazz']['round_step'] ?? 500);
        $platformMargin = $this->wallet->platformMarginForTenant($tenant);

        $category = trim((string) $request->query('category', ''));
        $brand = trim((string) $request->query('brand', ''));
        $search = trim((string) $request->query('search', ''));

        // Cache active PPOB catalog as plain arrays for 5 minutes (safe with file cache allowed_classes=false).
        $rawCatalog = Cache::remember('ppob:catalog:v4', 300, function (): array {
            return PpobProduct::active()
                ->orderBy('seller_price')
                ->get([
                    'id',
                    'buyer_sku_code',
                    'product_name',
                    'category',
                    'brand',
                    'type',
                    'seller_price',
                    'description',
                ])
                ->map(function (PpobProduct $p): array {
                    $arr = $p->toArray();
                    $arr['category'] = $this->resolveDisplayCategory($arr);

                    return $arr;
                })
                ->toArray();
        });

        $catalog = collect($rawCatalog);

        // Hide internal paid-inquiry helper SKUs (like apicek) from retail customer list.
        $retailCatalog = $catalog->filter(function (array $p) {
            $sku = strtolower((string) ($p['buyer_sku_code'] ?? ''));
            $name = strtolower((string) ($p['product_name'] ?? ''));

            return ! str_contains($sku, 'apicek')
                && ! str_contains($sku, 'cekpln')
                && ! str_contains($name, 'cek id pln')
                && ! str_contains($name, 'cek nama pln')
                && ! str_contains($name, 'cek nama token pln');
        });

        $priorityOrder = [
            'Pulsa' => 1,
            'Paket Data' => 2,
            'Listrik PLN' => 3,
            'Uang Elektronik' => 4,
            'Air PDAM' => 5,
            'BPJS' => 6,
            'Internet & TV' => 7,
            'Voucher' => 8,
            'Games' => 9,
            'Pascabayar' => 10,
            'Pajak PBB' => 11,
            'Kartu Kredit' => 12,
            'Bayar SPT' => 13,
            'Angsuran Kredit' => 14,
            'Belanja & Toko' => 15,
            'Pendidikan' => 16,
            'Paket SMS & Telpon' => 17,
        ];

        $categories = $retailCatalog
            ->pluck('category')
            ->filter()
            ->unique()
            ->sortBy(fn (string $c) => sprintf('%03d_%s', $priorityOrder[$c] ?? 999, $c))
            ->values();

        $filteredByCat = ($category !== '' && strtolower($category) !== 'semua')
            ? $retailCatalog->filter(fn (array $p) => strtolower((string) ($p['category'] ?? '')) === strtolower($category))
            : $retailCatalog;

        $brands = $filteredByCat->pluck('brand')->filter()->unique()->sort()->values();

        $filtered = $filteredByCat
            ->when(
                $brand !== '' && strtolower($brand) !== 'semua',
                fn ($col) => $col->filter(fn (array $p) => strtolower((string) ($p['brand'] ?? '')) === strtolower($brand))
            )
            ->when(
                $search !== '',
                function ($col) use ($search) {
                    $needle = mb_strtolower($search);

                    return $col->filter(
                        fn (array $p) => str_contains(mb_strtolower((string) ($p['product_name'] ?? '')), $needle)
                            || str_contains(mb_strtolower((string) ($p['brand'] ?? '')), $needle)
                            || str_contains(mb_strtolower((string) ($p['buyer_sku_code'] ?? '')), $needle)
                    );
                }
            )
            ->take(250)
            ->map(function (array $p) use ($platformMargin, $storeMarkup, $roundStep) {
                $sellerPrice = (float) ($p['seller_price'] ?? 0);
                $storeCost = (float) ($sellerPrice + $platformMargin);
                $calc = $this->wallet->calculateStoreSellingPrice($storeCost, $storeMarkup, $roundStep);

                return [
                    'id' => $p['id'],
                    'buyer_sku_code' => $p['buyer_sku_code'],
                    'product_name' => $p['product_name'],
                    'category' => $p['category'],
                    'brand' => $p['brand'],
                    'type' => $p['type'],
                    // Store sees store_cost (includes platform margin) as their modal price.
                    'seller_price' => $storeCost,
                    'selling_price' => $calc['selling_price'],
                    'markup' => $calc['effective_markup'],
                    'description' => $p['description'] ?? '',
                ];
            })
            ->values();

        return response()->json([
            'categories' => $categories,
            'brands' => $brands,
            'markup_amount' => $storeMarkup,
            'round_step' => $roundStep,
            'products' => $filtered,
        ]);
    }

    /**
     * Menormalkan kategori Digiflazz (prabayar & pascabayar) agar rapi,
     * tidak duplikat (mis. TV + TV Pascabayar -> Internet & TV), dan
     * langsung cocok dengan ikon khusus di grid PPOB.
     */
    private function resolveDisplayCategory(array $product): string
    {
        $category = trim((string) ($product['category'] ?? ''));
        $catLower = strtolower($category);
        $brand = strtolower(trim((string) ($product['brand'] ?? '')));
        $name = strtolower(trim((string) ($product['product_name'] ?? '')));
        $isPostpaid = strtolower((string) ($product['type'] ?? '')) === 'bill'
            || $catLower === 'pascabayar';

        if (! $isPostpaid) {
            if ($catLower === 'pulsa') {
                return 'Pulsa';
            }
            if ($catLower === 'data' || str_contains($catLower, 'paket data')) {
                return 'Paket Data';
            }
            if ($catLower === 'pln' || str_contains($catLower, 'listrik')) {
                return 'Listrik PLN';
            }
            if ($catLower === 'e-money' || $catLower === 'emoney' || str_contains($catLower, 'uang elektronik')) {
                return 'Uang Elektronik';
            }
            if ($catLower === 'tv' || str_contains($catLower, 'internet') || str_contains($catLower, 'streaming')) {
                return 'Internet & TV';
            }
            if (str_contains($catLower, 'voucher')) {
                return 'Voucher';
            }
            if (str_contains($catLower, 'game')) {
                return 'Games';
            }

            return $category !== '' ? $category : 'Lainnya';
        }

        $haystack = $brand.' '.$name;
        if (str_contains($haystack, 'pdam')) {
            return 'Air PDAM';
        }
        if (str_contains($haystack, 'bpjs')) {
            return 'BPJS';
        }
        if (
            str_contains($haystack, 'internet')
            || str_contains($haystack, 'indihome')
            || str_contains($haystack, 'telkom')
            || str_contains($haystack, 'tv')
            || str_contains($haystack, 'biznet')
            || str_contains($haystack, 'myrepublic')
        ) {
            return 'Internet & TV';
        }
        if (str_contains($haystack, 'pbb')) {
            return 'Pajak PBB';
        }
        if (str_contains($haystack, 'spt')) {
            return 'Bayar SPT';
        }
        if (str_contains($haystack, 'kartu kredit')) {
            return 'Kartu Kredit';
        }
        if (
            str_contains($haystack, 'multifinance')
            || str_contains($haystack, 'angsuran')
            || str_contains($haystack, 'fif')
            || str_contains($haystack, 'adira')
            || str_contains($haystack, 'baf')
            || str_contains($haystack, 'wom')
        ) {
            return 'Angsuran Kredit';
        }

        return 'Pascabayar';
    }

    public function inquiryPln(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'customer_no' => ['required', 'string', 'min:6', 'max:30'],
        ]);

        $service = new DigiflazzService;
        $res = $service->inquiry(trim($validated['customer_no']), 'pln');

        if (! is_array($res)) {
            return response()->json([
                'message' => 'Gagal mengecek ID Pelanggan PLN.',
            ], 502);
        }

        return response()->json([
            'customer_no' => $res['customer_no'] ?? trim($validated['customer_no']),
            'customer_name' => $res['name'] ?? $res['customer_name'] ?? null,
            'segment_power' => $res['segment_power'] ?? null,
            'status' => $res['status'] ?? null,
            'message' => $res['message'] ?? null,
        ]);
    }

    /**
     * Cek tagihan Pascabayar (BPJS, PDAM, PLN Pascabayar, Internet/TV, Multifinance, PBB).
     * Mengembalikan nama pelanggan, rincian tagihan, modal toko, dan harga jual yang
     * tersimpan aman di cache selama 15 menit untuk langkah `pay-pasca`.
     */
    public function inquiryBill(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $validated = $request->validate([
            'buyer_sku_code' => ['required', 'string', 'exists:ppob_products,buyer_sku_code'],
            'customer_no' => ['required', 'string', 'min:4', 'max:40'],
        ]);

        $product = PpobProduct::active()
            ->where('buyer_sku_code', $validated['buyer_sku_code'])
            ->first();

        if (! $product) {
            return response()->json(['message' => 'Layanan tagihan tidak aktif atau tidak ditemukan.'], 404);
        }

        $customerNo = preg_replace('/\s+/', '', trim($validated['customer_no']));
        $refId = 'BILL-'.$tenant->id.'-'.now()->format('YmdHis').'-'.strtoupper(substr(bin2hex(random_bytes(3)), 0, 6));

        $service = new DigiflazzService;
        $res = $service->inquiryBill($customerNo, $product->buyer_sku_code, $refId);

        if (! is_array($res)) {
            return response()->json([
                'message' => 'Gagal mengecek tagihan ke server Digiflazz. Coba beberapa saat lagi.',
            ], 502);
        }

        $status = strtolower((string) ($res['status'] ?? ''));
        $rc = (string) ($res['rc'] ?? '');
        if ($status !== 'sukses' && $rc !== '00') {
            return response()->json([
                'message' => $res['message'] ?? 'Tagihan tidak ditemukan atau sudah lunas.',
                'status' => $res['status'] ?? 'Gagal',
            ], 422);
        }

        // Digiflazz `price` = modal riil yang dipotong dari saldo Digiflazz pusat (sudah dipotong komisi).
        // `selling_price` = total tagihan + admin resmi. Memakai `price` membuat toko ikut untung
        // dari komisi Digiflazz sementara MejaKas tetap mendapat profit pasti via `platformMargin`.
        $digiflazzTotal = (float) ($res['price'] ?? $res['selling_price'] ?? 0);
        $officialTotal = (float) ($res['selling_price'] ?? $digiflazzTotal);
        $adminFee = (float) ($res['admin'] ?? $product->seller_price ?? 0);
        $billAmount = max(0, $officialTotal - $adminFee);

        if ($digiflazzTotal <= 0) {
            return response()->json([
                'message' => 'Nominal tagihan Rp 0 atau sudah lunas.',
            ], 422);
        }

        $platformMargin = $this->wallet->platformMarginForTenant($tenant);
        $storeCost = $digiflazzTotal + $platformMargin;
        $defaultStoreMarkup = (int) ($tenant->settings['digiflazz']['markup_amount'] ?? 1500);
        $roundStep = (int) ($tenant->settings['digiflazz']['round_step'] ?? 500);
        $pricing = $this->wallet->calculateStoreSellingPrice($storeCost, $defaultStoreMarkup, $roundStep);

        $desc = is_array($res['desc'] ?? null) ? $res['desc'] : [];
        $period = null;
        if (! empty($desc['lembar_tagihan'])) {
            $period = $desc['lembar_tagihan'].' bulan';
        } elseif (! empty($desc['jumlah_peserta'])) {
            $period = $desc['jumlah_peserta'].' peserta';
        } elseif (! empty($desc['periode'])) {
            $period = (string) $desc['periode'];
        }

        $customerName = (string) ($res['customer_name'] ?? $res['name'] ?? $customerNo);

        // Simpan hasil inquiry terverifikasi di cache 15 menit agar nominal tidak bisa dimanipulasi klien.
        Cache::put("ppob:bill_inquiry:{$tenant->id}:{$refId}", [
            'ref_id' => $refId,
            'buyer_sku_code' => $product->buyer_sku_code,
            'customer_no' => $customerNo,
            'customer_name' => $customerName,
            'digiflazz_price' => $digiflazzTotal,
            'bill_amount' => $billAmount,
            'admin_fee' => $adminFee,
            'period' => $period,
        ], now()->addMinutes(15));

        return response()->json([
            'ref_id' => $refId,
            'buyer_sku_code' => $product->buyer_sku_code,
            'product_name' => $product->product_name,
            'customer_no' => $customerNo,
            'customer_name' => $customerName,
            'bill_amount' => $billAmount,
            'admin_fee' => $adminFee,
            'store_cost' => $storeCost,
            'selling_price' => $pricing['selling_price'],
            'markup' => $pricing['effective_markup'],
            'period' => $period,
            'detail' => $desc,
            'message' => $res['message'] ?? 'Tagihan ditemukan.',
        ]);
    }

    public function purchase(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $validated = $request->validate([
            'buyer_sku_code' => ['required', 'string', 'exists:ppob_products,buyer_sku_code'],
            'customer_no' => ['required', 'string', 'min:4', 'max:40'],
            'customer_name' => ['nullable', 'string', 'max:120'],
            'selling_price' => ['nullable', 'numeric', 'min:0'],
            'payment_method' => ['nullable', 'string', 'max:50'],
            'idempotency_key' => ['nullable', 'string', 'max:80'],
            'inquiry_ref_id' => ['nullable', 'string', 'max:80'],
        ]);

        $product = PpobProduct::active()
            ->where('buyer_sku_code', $validated['buyer_sku_code'])
            ->first();

        if (! $product) {
            return response()->json([
                'message' => 'Produk PPOB tidak aktif atau tidak ditemukan.',
            ], 404);
        }

        $isBill = strtolower((string) $product->type) === 'bill';
        $customerNo = preg_replace('/\s+/', '', trim($validated['customer_no']));
        $resolvedCustomerName = $validated['customer_name'] ?? null;

        if ($isBill) {
            $inquiryRef = trim((string) ($validated['inquiry_ref_id'] ?? ''));
            if ($inquiryRef === '') {
                return response()->json([
                    'message' => 'Silakan cek tagihan terlebih dahulu sebelum membayar.',
                ], 422);
            }

            $cachedInquiry = Cache::get("ppob:bill_inquiry:{$tenant->id}:{$inquiryRef}");
            if (
                ! is_array($cachedInquiry)
                || ($cachedInquiry['buyer_sku_code'] ?? '') !== $product->buyer_sku_code
                || ($cachedInquiry['customer_no'] ?? '') !== $customerNo
            ) {
                return response()->json([
                    'message' => 'Sesi cek tagihan sudah kedaluwarsa. Silakan cek tagihan ulang.',
                ], 422);
            }

            $digiflazzPrice = (float) ($cachedInquiry['digiflazz_price'] ?? 0);
            $resolvedCustomerName = $resolvedCustomerName ?: ($cachedInquiry['customer_name'] ?? null);
            $refId = $inquiryRef;
        } else {
            $digiflazzPrice = (float) $product->seller_price;
            $refId = ! empty($validated['idempotency_key'])
                ? 'DF-'.$tenant->id.'-'.substr(preg_replace('/[^A-Za-z0-9\-]/', '', $validated['idempotency_key']), 0, 40)
                : 'DF-'.$tenant->id.'-'.now()->format('YmdHis').'-'.strtoupper(substr(bin2hex(random_bytes(3)), 0, 6));
        }

        $platformMargin = $this->wallet->platformMarginForTenant($tenant);
        $storeCost = $digiflazzPrice + $platformMargin;

        $defaultStoreMarkup = (int) ($tenant->settings['digiflazz']['markup_amount'] ?? 1500);
        $roundStep = (int) ($tenant->settings['digiflazz']['round_step'] ?? 500);
        $defaultPricing = $this->wallet->calculateStoreSellingPrice($storeCost, $defaultStoreMarkup, $roundStep);

        $sellingPrice = isset($validated['selling_price']) && (float) $validated['selling_price'] >= $storeCost
            ? (float) $validated['selling_price']
            : $defaultPricing['selling_price'];
        $storeProfit = max(0, $sellingPrice - $storeCost);

        // Idempotency guard: if same refId already processed, return existing order without double-charging.
        $existingOrder = Order::where('tenant_id', $tenant->id)
            ->where('digiflazz_ref_id', $refId)
            ->with('items')
            ->first();
        if ($existingOrder) {
            return response()->json([
                'message' => 'Transaksi sudah diproses sebelumnya.',
                'wallet_balance' => (float) ($tenant->fresh()->ppob_balance ?? 0),
                'transaction' => $this->formatOrder($existingOrder),
            ], 200);
        }

        $orderNumber = 'PPOB-'.now()->format('YmdHis').'-'.strtoupper(substr(bin2hex(random_bytes(3)), 0, 6));

        // Step 1: Atomically lock tenant balance, deduct storeCost, and create pending Order.
        try {
            $order = DB::transaction(function () use (
                $tenant,
                $request,
                $product,
                $customerNo,
                $validated,
                $orderNumber,
                $refId,
                $digiflazzPrice,
                $platformMargin,
                $storeCost,
                $sellingPrice,
                $storeProfit,
                $resolvedCustomerName
            ) {
                $order = Order::create([
                    'type' => 'ppob',
                    'order_number' => $orderNumber,
                    'user_id' => $request->user()->id,
                    'tenant_id' => $tenant->id,
                    'status' => 'processing',
                    'subtotal' => $sellingPrice,
                    'shipping_cost' => 0,
                    'total' => $sellingPrice,
                    'payment_status' => 'paid',
                    'payment_method' => $validated['payment_method'] ?? 'Tunai',
                    'shipping_address' => 'PPOB - Digital Product',
                    'recipient_name' => $resolvedCustomerName ?? $customerNo,
                    'recipient_phone' => $customerNo,
                    'customer_phone' => $customerNo,
                    'digiflazz_ref_id' => $refId,
                    'digiflazz_status' => 'Pending',
                    'ppob_category' => $product->category,
                    'ppob_brand' => $product->brand,
                    'ppob_buyer_sku_code' => $product->buyer_sku_code,
                    'ppob_customer_name' => $resolvedCustomerName,
                    'ppob_seller_price' => $digiflazzPrice,
                    'ppob_markup' => $storeProfit,
                    'ppob_platform_margin' => $platformMargin,
                ]);

                OrderItem::create([
                    'order_id' => $order->id,
                    'product_id' => null,
                    'product_name' => $product->product_name,
                    'price' => $sellingPrice,
                    'quantity' => 1,
                    'subtotal' => $sellingPrice,
                ]);

                $this->wallet->debit(
                    tenant: $tenant,
                    amount: $storeCost,
                    referenceCode: 'debit:'.$refId,
                    userId: $request->user()->id,
                    orderId: $order->id,
                    notes: "Beli {$product->product_name} ({$customerNo})",
                );

                return $order;
            });
        } catch (RuntimeException $e) {
            return response()->json([
                'message' => $e->getMessage(),
                'wallet_balance' => (float) ($tenant->fresh()->ppob_balance ?? 0),
            ], 422);
        }

        // Step 2: Execute prepaid top-up OR postpaid bill payment via Mejakas central Digiflazz account.
        $service = new DigiflazzService;
        $df = $isBill
            ? $service->payBill($customerNo, $product->buyer_sku_code, $refId)
            : $service->topUp($customerNo, $product->buyer_sku_code, $refId);

        if ($isBill) {
            Cache::forget("ppob:bill_inquiry:{$tenant->id}:{$refId}");
        }

        if (is_array($df)) {
            $dfStatus = (string) ($df['status'] ?? 'Pending');
            $orderStatus = match (strtolower($dfStatus)) {
                'sukses' => 'completed',
                'gagal' => 'cancelled',
                default => 'processing',
            };

            $order->update([
                'status' => $orderStatus,
                'digiflazz_status' => $dfStatus,
                'digiflazz_message' => $df['message'] ?? null,
                'digiflazz_sn' => $df['sn'] ?? null,
            ]);
        } else {
            $order->update([
                'status' => 'cancelled',
                'digiflazz_status' => 'Gagal',
                'digiflazz_message' => 'Tidak ada respons dari server Digiflazz.',
            ]);
        }

        // Step 3: Auto-refund store wallet atomically if Digiflazz failed.
        if (strtolower((string) $order->digiflazz_status) === 'gagal') {
            $this->wallet->refund(
                tenant: $tenant,
                amount: $storeCost,
                referenceCode: 'refund:'.$refId,
                userId: $request->user()->id,
                orderId: $order->id,
                notes: "Auto-refund gagal {$product->product_name} ({$customerNo})",
            );
        }

        $order->refresh()->load('items');
        $newBalance = (float) ($tenant->fresh()->ppob_balance ?? 0);
        $isFailed = strtolower((string) $order->digiflazz_status) === 'gagal';

        return response()->json([
            'message' => strtolower((string) $order->digiflazz_status) === 'sukses'
                ? 'Transaksi PPOB berhasil!'
                : ($isFailed
                    ? ($order->digiflazz_message ?: 'Transaksi gagal.').' Saldo dompet otomatis dikembalikan.'
                    : 'Transaksi sedang diproses Digiflazz (Pending).'),
            'wallet_balance' => $newBalance,
            'transaction' => $this->formatOrder($order),
        ], $isFailed ? 422 : 201);
    }

    public function transactions(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $orders = Order::where('tenant_id', $tenant->id)
            ->where('type', 'ppob')
            ->with('items')
            ->latest()
            ->limit(100)
            ->get()
            ->map(fn (Order $o) => $this->formatOrder($o))
            ->values();

        return response()->json([
            'transactions' => $orders,
        ]);
    }

    public function refreshTransaction(Request $request, Order $order): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant || (int) $order->tenant_id !== (int) $tenant->id || $order->type !== 'ppob') {
            abort(404);
        }

        if (! $order->digiflazz_ref_id) {
            return response()->json(['message' => 'Ref ID transaksi tidak ditemukan.'], 422);
        }

        $service = new DigiflazzService;
        $df = $service->checkStatus($order->digiflazz_ref_id);

        if (is_array($df) && isset($df['status'])) {
            $dfStatus = (string) $df['status'];
            $orderStatus = match (strtolower($dfStatus)) {
                'sukses' => 'completed',
                'gagal' => 'cancelled',
                default => 'processing',
            };

            $order->update([
                'status' => $orderStatus,
                'digiflazz_status' => $dfStatus,
                'digiflazz_message' => $df['message'] ?? $order->digiflazz_message,
                'digiflazz_sn' => $df['sn'] ?? $order->digiflazz_sn,
            ]);

            if (strtolower($dfStatus) === 'gagal') {
                $storeCost = (float) ($order->ppob_seller_price ?? 0) + (float) ($order->ppob_platform_margin ?? 0);
                if ($storeCost > 0) {
                    $this->wallet->refund(
                        tenant: $tenant,
                        amount: $storeCost,
                        referenceCode: 'refund:'.$order->digiflazz_ref_id,
                        userId: $request->user()->id,
                        orderId: $order->id,
                        notes: "Auto-refund gagal {$order->order_number}",
                    );
                }
            }
        }

        $order->refresh()->load('items');

        return response()->json([
            'message' => 'Status transaksi: '.($order->digiflazz_status ?? 'Pending'),
            'wallet_balance' => (float) ($tenant->fresh()->ppob_balance ?? 0),
            'transaction' => $this->formatOrder($order),
        ]);
    }

    public function walletLedgers(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $ledgers = PpobWalletLedger::where('tenant_id', $tenant->id)
            ->latest()
            ->limit(60)
            ->get()
            ->map(fn (PpobWalletLedger $l) => $this->formatLedger($l))
            ->values();

        return response()->json([
            'wallet_balance' => (float) ($tenant->fresh()->ppob_balance ?? 0),
            'ledgers' => $ledgers,
        ]);
    }

    public function createTopUp(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $validated = $request->validate([
            'amount' => ['required', 'numeric', 'min:10000', 'max:10000000'],
            'payment_method' => ['required', Rule::in(['qris', 'bank_transfer'])],
            'bank' => ['nullable', Rule::in(['bca', 'bni', 'bri', 'mandiri', 'permata'])],
        ]);

        try {
            $ledger = $this->wallet->createTopUp(
                tenant: $tenant,
                user: $request->user(),
                amount: (float) $validated['amount'],
                paymentMethod: $validated['payment_method'],
                bank: $validated['bank'] ?? 'bca',
            );
        } catch (RuntimeException $e) {
            return response()->json(['message' => $e->getMessage()], 502);
        }

        return response()->json([
            'message' => 'Tagihan isi saldo berhasil dibuat. Selesaikan pembayaran untuk menambah saldo otomatis.',
            'topup' => $this->formatLedger($ledger),
        ], 201);
    }

    public function syncTopUp(Request $request, PpobWalletLedger $ledger): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant || (int) $ledger->tenant_id !== (int) $tenant->id || $ledger->type !== 'topup') {
            abort(404);
        }

        $updated = $this->wallet->syncTopUpStatus($ledger);

        return response()->json([
            'message' => $updated->status === 'completed'
                ? 'Pembayaran diterima! Saldo PPOB Anda telah bertambah.'
                : ($updated->status === 'failed'
                    ? 'Pembayaran kedaluwarsa atau dibatalkan.'
                    : 'Pembayaran masih menunggu (Pending).'),
            'wallet_balance' => (float) ($tenant->fresh()->ppob_balance ?? 0),
            'topup' => $this->formatLedger($updated),
        ]);
    }

    private function isManager(int $userId, int $tenantId): bool
    {
        if (request()->user()?->hasRole('super-admin')) {
            return true;
        }

        return TenantUser::where('user_id', $userId)
            ->where('tenant_id', $tenantId)
            ->whereIn('role', ['owner', 'admin'])
            ->exists();
    }

    private function formatOrder(Order $o): array
    {
        $storeCost = (float) ($o->ppob_seller_price ?? 0) + (float) ($o->ppob_platform_margin ?? 0);

        return [
            'id' => $o->id,
            'order_number' => $o->order_number,
            'ref_id' => $o->digiflazz_ref_id,
            'product_name' => $o->items->first()?->product_name ?? $o->ppob_buyer_sku_code,
            'category' => $o->ppob_category ?? 'PPOB',
            'brand' => $o->ppob_brand ?? '',
            'buyer_sku_code' => $o->ppob_buyer_sku_code ?? '',
            'customer_no' => $o->customer_phone ?? $o->recipient_phone ?? '',
            'customer_name' => $o->ppob_customer_name,
            'seller_price' => $storeCost,
            'selling_price' => (float) $o->total,
            'markup' => (float) ($o->ppob_markup ?? 0),
            'payment_method' => $o->payment_method ?? 'Tunai',
            'digiflazz_status' => $o->digiflazz_status ?? 'Pending',
            'digiflazz_sn' => $o->digiflazz_sn,
            'digiflazz_message' => $o->digiflazz_message,
            'created_at' => $o->created_at?->toIso8601String(),
        ];
    }

    private function formatLedger(PpobWalletLedger $l): array
    {
        return [
            'id' => $l->id,
            'type' => $l->type,
            'amount' => (float) $l->amount,
            'balance_before' => (float) $l->balance_before,
            'balance_after' => (float) $l->balance_after,
            'reference_code' => $l->reference_code,
            'status' => $l->status,
            'payment_method' => $l->payment_method,
            'midtrans_order_id' => $l->midtrans_order_id,
            'payment_payload' => $l->payment_payload,
            'notes' => $l->notes,
            'created_at' => $l->created_at?->toIso8601String(),
        ];
    }
}
