<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Category;
use App\Models\Customer;
use App\Models\CustomerReceivable;
use App\Models\CustomerReceivablePayment;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\Shift;
use App\Models\StockMovement;
use App\Models\StoreCustomer;
use App\Models\TenantUser;
use App\Models\Transaction;
use App\Models\TransactionDetail;
use App\Models\Voucher;
use App\Services\AiProductScannerService;
use App\Services\BarcodeService;
use App\Services\PointService;
use App\Services\QrisDynamicService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use InvalidArgumentException;

class PosController extends Controller
{
    public function bootstrap(Request $request): JsonResponse
    {
        $tenant = tenant();

        $categories = Category::orderBy('name')
            ->get(['id', 'name'])
            ->map(fn ($c) => [
                'id' => $c->id,
                'name' => $c->name,
            ]);

        $hasUnitCol = \Illuminate\Support\Facades\Schema::hasColumn('products', 'unit');
        $productCols = ['id', 'sku', 'barcode', 'name', 'price', 'stock', 'category_id', 'image'];
        if ($hasUnitCol) {
            $productCols[] = 'unit';
        }

        $products = Product::with(['category:id,name', 'variants:id,product_id,name,sku,additional_price,stock'])
            ->where('status', 'active')
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->get($productCols)
            ->map(fn (Product $p) => [
                'id' => $p->id,
                'sku' => $p->sku,
                'barcode' => $p->barcode,
                'name' => $p->name,
                'price' => (float) $p->price,
                'stock' => (int) $p->stock,
                'unit' => $hasUnitCol ? ($p->unit ?: 'pcs') : 'pcs',
                'category_id' => $p->category_id,
                'category_name' => $p->category?->name ?? 'Umum',
                'image_url' => $p->image_url ? (str_starts_with($p->image_url, 'http') ? $p->image_url : url($p->image_url)) : null,
                'variants' => $p->variants->map(fn ($v) => [
                    'id' => $v->id,
                    'name' => $v->name,
                    'sku' => $v->sku,
                    'additional_price' => (float) $v->additional_price,
                    'stock' => (int) $v->stock,
                ])->values(),
            ]);

        $paymentMethods = PaymentMethod::where('is_active', true)
            ->orderBy('id')
            ->get(['id', 'name', 'type'])
            ->map(fn ($pm) => [
                'id' => $pm->id,
                'name' => $pm->name,
                'type' => $pm->type,
            ]);

        $activeShift = Shift::where('user_id', $request->user()->id)
            ->whereNull('end_time')
            ->first(['id', 'start_time', 'starting_cash']);

        $customers = Customer::query()
            ->join('store_customer', function ($join) {
                $join->on('customers.id', '=', 'store_customer.customer_id')
                    ->where('store_customer.tenant_id', '=', tenant_id());
            })
            ->select([
                'customers.id',
                'customers.name',
                'customers.phone',
                'store_customer.loyalty_points',
            ])
            ->orderBy('customers.name')
            ->take(100)
            ->get()
            ->map(fn ($c) => [
                'id' => $c->id,
                'name' => $c->name,
                'phone' => $c->phone,
                'loyalty_points' => (int) ($c->loyalty_points ?? 0),
            ]);

        $vouchers = Voucher::where('is_active', true)
            ->where(fn ($q) => $q->whereNull('valid_from')->orWhere('valid_from', '<=', now()))
            ->where(fn ($q) => $q->whereNull('valid_until')->orWhere('valid_until', '>=', now()))
            ->orderBy('name')
            ->get([
                'id',
                'code',
                'name',
                'type',
                'value',
                'min_order_amount',
                'max_discount',
                'max_uses',
                'used_count',
            ])
            ->filter(fn (Voucher $v) => ! $v->max_uses || $v->used_count < $v->max_uses)
            ->map(fn (Voucher $v) => [
                'id' => $v->id,
                'code' => $v->code,
                'name' => $v->name,
                'type' => $v->type,
                'value' => (float) $v->value,
                'min_order_amount' => (float) ($v->min_order_amount ?? 0),
                'max_discount' => $v->max_discount !== null ? (float) $v->max_discount : null,
                'max_uses' => ($v->max_uses !== null && (int) $v->max_uses > 0) ? (int) $v->max_uses : null,
                'used_count' => (int) ($v->used_count ?? 0),
            ])
            ->values();

        return response()->json([
            'categories' => $categories,
            'products' => $products,
            'payment_methods' => $paymentMethods,
            'customers' => $customers,
            'vouchers' => $vouchers,
            'active_shift' => $activeShift ? [
                'id' => $activeShift->id,
                'start_time' => $activeShift->start_time?->toIso8601String(),
                'starting_cash' => (float) $activeShift->starting_cash,
            ] : null,
            'store' => $tenant ? [
                'id' => $tenant->id,
                'slug' => $tenant->slug,
                'name' => $tenant->name,
                'business_category' => \App\Support\BusinessCategories::normalize($tenant->business_category),
                'address' => $tenant->address ?? '',
                'phone' => $tenant->phone ?? '',
                'logo_url' => $tenant->logo ? Storage::disk('public')->url($tenant->logo) : null,
                'receipt_footer' => $tenant->settings['receipt_footer'] ?? 'TERIMA KASIH',
                'paper_size' => (int) ($tenant->settings['printing']['paper_size'] ?? 58),
                'qris_configured' => ! empty($tenant->settings['qris_static_payload']),
                'qris_merchant_name' => $tenant->settings['qris_merchant_name'] ?? null,
                'qris_merchant_city' => $tenant->settings['qris_merchant_city'] ?? null,
            ] : null,
        ]);
    }

    public function scanBarcode(string $barcode, BarcodeService $barcodeService): JsonResponse
    {
        $result = $barcodeService->lookup($barcode);

        if (! $result) {
            return response()->json([
                'found' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        return response()->json([
            'found' => true,
            'product' => $result,
        ]);
    }

    public function aiScan(Request $request, AiProductScannerService $scanner): JsonResponse
    {
        $request->validate([
            'image' => ['required', 'file', 'mimes:jpeg,jpg,png,webp,heic,heif', 'max:8192'],
        ]);

        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        try {
            $result = $scanner->scanImage(
                $request->file('image'),
                $tenant,
                (int) $request->user()->id,
            );

            return response()->json($result);
        } catch (\RuntimeException $e) {
            return response()->json(['message' => $e->getMessage()], 422);
        }
    }

    public function dynamicQris(Request $request, QrisDynamicService $qris): JsonResponse
    {
        $validated = $request->validate([
            'amount' => ['required', 'integer', 'min:1', 'max:1000000000'],
        ]);

        $tenant = tenant();
        $staticPayload = trim((string) ($tenant?->settings['qris_static_payload'] ?? ''));

        if ($staticPayload === '') {
            return response()->json([
                'configured' => false,
                'message' => 'QRIS statis toko belum diatur. Silakan unggah QRIS di menu Pengaturan QRIS.',
            ], 422);
        }

        try {
            $info = $qris->parseAndValidate($staticPayload);
            $amount = (int) $validated['amount'];
            $dynamicPayload = $qris->generateDynamicPayload($info['payload'], $amount);

            return response()->json([
                'configured' => true,
                'payload' => $dynamicPayload,
                'merchant_name' => $tenant->settings['qris_merchant_name'] ?? $info['merchant_name'],
                'merchant_city' => $tenant->settings['qris_merchant_city'] ?? $info['merchant_city'],
                'amount' => $amount,
                'svg' => $qris->renderSvg($dynamicPayload, 6),
            ]);
        } catch (InvalidArgumentException $e) {
            return response()->json([
                'configured' => false,
                'message' => $e->getMessage(),
            ], 422);
        }
    }

    public function updateStoreQris(Request $request, QrisDynamicService $qris): JsonResponse
    {
        $tenant = tenant();

        if (! $tenant) {
            abort(404);
        }

        $validated = $request->validate([
            'qris_static_payload' => ['nullable', 'string', 'max:1000'],
        ]);

        $raw = trim((string) ($validated['qris_static_payload'] ?? ''));

        if ($raw === '') {
            $settings = $tenant->settings ?? [];
            $settings['qris_static_payload'] = null;
            $settings['qris_merchant_name'] = null;
            $settings['qris_merchant_city'] = null;
            $tenant->settings = $settings;
            $tenant->save();

            return response()->json([
                'message' => 'QRIS statis toko berhasil dihapus.',
                'qris_configured' => false,
                'qris_merchant_name' => null,
                'qris_merchant_city' => null,
            ]);
        }

        try {
            $info = $qris->parseAndValidate($raw);
        } catch (InvalidArgumentException $e) {
            return response()->json([
                'message' => $e->getMessage(),
            ], 422);
        }

        $settings = $tenant->settings ?? [];
        $settings['qris_static_payload'] = $info['payload'];
        $settings['qris_merchant_name'] = $info['merchant_name'];
        $settings['qris_merchant_city'] = $info['merchant_city'];
        $tenant->settings = $settings;
        $tenant->save();

        return response()->json([
            'message' => 'QRIS statis toko berhasil disimpan.',
            'qris_configured' => true,
            'qris_merchant_name' => $info['merchant_name'],
            'qris_merchant_city' => $info['merchant_city'],
        ]);
    }

    public function storeTransaction(Request $request): JsonResponse
    {
        $activeShift = Shift::where('user_id', $request->user()->id)
            ->whereNull('end_time')
            ->first();

        if (! $activeShift) {
            return response()->json([
                'message' => 'Sesi Kasir (Shift) belum dibuka! Silakan buka shift terlebih dahulu.',
            ], 422);
        }

        $validated = $request->validate([
            'items' => ['required', 'array', 'min:1'],
            'items.*.product_id' => ['required', 'exists:products,id'],
            'items.*.product_variant_id' => ['nullable', 'exists:product_variants,id'],
            'items.*.quantity' => ['required', 'integer', 'min:1'],
            'items.*.notes' => ['nullable', 'string', 'max:255'],
            'tax_amount' => ['nullable', 'numeric', 'min:0'],
            'discount_amount' => ['nullable', 'numeric', 'min:0'],
            'paid_amount' => ['required', 'numeric', 'min:0'],
            'payment_method_id' => ['required', 'exists:payment_methods,id'],
            'order_type' => ['nullable', 'in:direct,service,pre_order'],
            'table_number' => ['nullable', 'string', 'max:10'],
            'customer_id' => ['nullable', 'exists:customers,id'],
            'voucher_id' => ['nullable', 'exists:vouchers,id'],
            'redeemed_points' => ['nullable', 'integer', 'min:0'],
            'is_kasbon' => ['nullable', 'boolean'],
            'due_date' => ['nullable', 'date'],
            'kasbon_notes' => ['nullable', 'string', 'max:300'],
            'client_ref' => ['nullable', 'string', 'max:64'],
        ]);

        // Idempotency guard untuk sinkronisasi Mode Offline Kasir:
        // Jika transaksi dengan client_ref yang sama sudah pernah tersimpan,
        // kembalikan transaksi lama tanpa membuat duplikat atau memotong stok 2x.
        $clientRef = isset($validated['client_ref'])
            ? trim((string) $validated['client_ref'])
            : '';
        if ($clientRef !== '') {
            $existing = Transaction::where('client_ref', $clientRef)
                ->with(['details', 'paymentMethod:id,name,type', 'user:id,name', 'customer:id,name'])
                ->first();
            if ($existing) {
                return response()->json([
                    'message' => 'Transaksi offline sudah tersinkron sebelumnya.',
                    'already_synced' => true,
                    'transaction' => $this->formatTransaction($existing),
                ], 200);
            }
        }

        $transaction = null;

        try {
            DB::transaction(function () use ($validated, $request, $activeShift, $clientRef, &$transaction) {
                $itemsWithPrices = [];
                $calculatedSubtotal = 0.0;

                foreach ($validated['items'] as $item) {
                    $product = Product::lockForUpdate()->findOrFail($item['product_id']);

                    $variant = null;
                    if (! empty($item['product_variant_id'])) {
                        $variant = ProductVariant::lockForUpdate()->findOrFail($item['product_variant_id']);

                        if ($variant->product_id !== $product->id) {
                            throw new \RuntimeException("Varian {$variant->name} bukan milik produk {$product->name}.");
                        }
                    }

                    $pricePerUnit = round((float) $product->price + (float) ($variant?->additional_price ?? 0), 2);

                    $itemsWithPrices[] = [
                        ...$item,
                        'product' => $product,
                        'variant' => $variant,
                        'price' => $pricePerUnit,
                    ];

                    $calculatedSubtotal = round(
                        $calculatedSubtotal + $pricePerUnit * (int) $item['quantity'],
                        2,
                    );
                }

                $taxAmount = round((float) ($validated['tax_amount'] ?? 0), 2);
                $manualDiscount = round((float) ($validated['discount_amount'] ?? 0), 2);

                $voucherDiscount = 0.0;
                $voucher = null;
                if (! empty($validated['voucher_id'])) {
                    $voucher = Voucher::lockForUpdate()->findOrFail($validated['voucher_id']);
                    if ((int) $voucher->tenant_id !== (int) tenant_id()) {
                        throw new \RuntimeException('Voucher tidak ditemukan di toko ini.');
                    }
                    $eligibleAmount = $calculatedSubtotal + $taxAmount - $manualDiscount;
                    if (! $voucher->isValid($eligibleAmount)) {
                        throw new \RuntimeException('Voucher sudah tidak berlaku.');
                    }
                    $voucherDiscount = $voucher->calculateDiscount($eligibleAmount);
                }

                $pointDiscount = 0.0;
                $redeemedPoints = (int) ($validated['redeemed_points'] ?? 0);
                if ($redeemedPoints > 0) {
                    if (empty($validated['customer_id'])) {
                        throw new \RuntimeException('Pelanggan wajib dipilih untuk penukaran poin.');
                    }
                    $pointConfig = PointService::getConfig();
                    if ($redeemedPoints < (int) ($pointConfig['min_redeem_points'] ?? 0)) {
                        throw new \RuntimeException('Poin penukaran belum mencapai batas minimum.');
                    }
                    $storeCustomer = StoreCustomer::lockForUpdate()
                        ->where('customer_id', $validated['customer_id'])
                        ->where('tenant_id', tenant_id())
                        ->first();
                    if (! $storeCustomer || $storeCustomer->loyalty_points < $redeemedPoints) {
                        throw new \RuntimeException('Poin pelanggan tidak mencukupi.');
                    }
                    $pointDiscount = round($redeemedPoints * (float) ($pointConfig['point_value'] ?? 0), 2);
                }

                $calculatedTotal = round(
                    $calculatedSubtotal + $taxAmount - $manualDiscount - $voucherDiscount - $pointDiscount,
                    2,
                );

                if ($calculatedTotal < 0) {
                    throw new \RuntimeException('Total diskon melebihi total belanja.');
                }

                $isKasbon = (bool) ($validated['is_kasbon'] ?? false);
                $paidAmount = round((float) $validated['paid_amount'], 2);

                if ($isKasbon) {
                    if (empty($validated['customer_id'])) {
                        throw new \RuntimeException('Pilih pelanggan terlebih dahulu untuk transaksi Kasbon.');
                    }
                    $customerLinked = StoreCustomer::where('tenant_id', tenant_id())
                        ->where('customer_id', $validated['customer_id'])
                        ->exists();
                    if (! $customerLinked) {
                        throw new \RuntimeException('Pelanggan tidak terdaftar pada toko ini.');
                    }
                    if ($paidAmount > $calculatedTotal) {
                        $paidAmount = $calculatedTotal;
                    }
                } elseif ($paidAmount < $calculatedTotal) {
                    throw new \RuntimeException('Uang pembayaran tidak mencukupi.');
                }

                $transactionCode = 'TRX-'.now()->format('Ymd').'-'.strtoupper(bin2hex(random_bytes(3)));
                $changeAmount = $isKasbon ? 0.0 : round($paidAmount - $calculatedTotal, 2);

                $transaction = Transaction::create([
                    'tenant_id' => tenant_id(),
                    'transaction_code' => $transactionCode,
                    'client_ref' => $clientRef !== '' ? $clientRef : null,
                    'subtotal_amount' => $calculatedSubtotal,
                    'tax_amount' => $taxAmount,
                    'discount_amount' => $manualDiscount + $voucherDiscount + $pointDiscount,
                    'total_amount' => $calculatedTotal,
                    'paid_amount' => $paidAmount,
                    'change_amount' => $changeAmount,
                    'payment_method_id' => $validated['payment_method_id'],
                    'shift_id' => $activeShift->id,
                    'user_id' => $request->user()->id,
                    'order_type' => $validated['order_type'] ?? 'direct',
                    'table_number' => $validated['table_number'] ?? null,
                    'status' => 'completed',
                    'customer_id' => $validated['customer_id'] ?? null,
                    'voucher_id' => $validated['voucher_id'] ?? null,
                    'redeemed_points' => $redeemedPoints,
                ]);

                if ($isKasbon) {
                    $remaining = round($calculatedTotal - $paidAmount, 2);
                    $receivable = CustomerReceivable::create([
                        'customer_id' => (int) $validated['customer_id'],
                        'transaction_id' => $transaction->id,
                        'user_id' => $request->user()->id,
                        'invoice_code' => $transactionCode,
                        'total_amount' => $calculatedTotal,
                        'paid_amount' => $paidAmount,
                        'remaining_amount' => $remaining,
                        'status' => $remaining <= 0 ? 'paid' : ($paidAmount > 0 ? 'partial' : 'unpaid'),
                        'due_date' => $validated['due_date'] ?? null,
                        'notes' => ! empty($validated['kasbon_notes']) ? trim((string) $validated['kasbon_notes']) : null,
                    ]);

                    if ($paidAmount > 0) {
                        CustomerReceivablePayment::create([
                            'receivable_id' => $receivable->id,
                            'user_id' => $request->user()->id,
                            'shift_id' => $activeShift->id,
                            'amount' => $paidAmount,
                            'payment_method' => 'DP Kasir',
                            'notes' => "DP awal transaksi {$transactionCode}",
                            'paid_at' => now(),
                        ]);
                    }
                }

                foreach ($itemsWithPrices as $item) {
                    $product = $item['product'];
                    $variant = $item['variant'];

                    if ($product->stock < $item['quantity']) {
                        throw new \RuntimeException("Stok {$product->name} tidak cukup (Sisa: {$product->stock}).");
                    }

                    $stockBefore = $product->stock;

                    if ($variant) {
                        if ($variant->stock < $item['quantity']) {
                            throw new \RuntimeException("Stok varian {$variant->name} tidak cukup (Sisa: {$variant->stock}).");
                        }
                        $variant->decrement('stock', (int) $item['quantity']);
                    }

                    $detailData = [
                        'transaction_id' => $transaction->id,
                        'product_id' => $product->id,
                        'product_name' => $product->name,
                        'variant_name' => $variant?->name,
                        'quantity' => (int) $item['quantity'],
                        'price' => $item['price'],
                        'subtotal' => round($item['price'] * (int) $item['quantity'], 2),
                        'notes' => $item['notes'] ?? null,
                    ];
                    if (\App\Services\HppService::hasTransactionDetailCostColumn()) {
                        $detailData['cost_price'] = round((float) ($product->cost_price ?? 0), 2);
                    }
                    TransactionDetail::create($detailData);

                    $product->decrement('stock', (int) $item['quantity']);
                    BarcodeService::bustForProductId($product->id);

                    StockMovement::create([
                        'tenant_id' => tenant_id(),
                        'product_id' => $product->id,
                        'product_variant_id' => $variant?->id,
                        'user_id' => $request->user()->id,
                        'type' => 'out',
                        'quantity' => (int) $item['quantity'],
                        'stock_before' => $stockBefore,
                        'stock_after' => $stockBefore - (int) $item['quantity'],
                        'reference_type' => Transaction::class,
                        'reference_id' => $transaction->id,
                        'reason' => 'pos_sale',
                        'notes' => "TRX: {$transaction->transaction_code}",
                    ]);
                }

                if ($voucher) {
                    $voucher->increment('used_count');
                    if (! empty($validated['customer_id'])) {
                        $customer = Customer::findOrFail($validated['customer_id']);
                        $customer->vouchers()->attach($voucher->id, [
                            'tenant_id' => tenant_id(),
                            'redeemed_at' => now(),
                        ]);
                    }
                }

                if ($redeemedPoints > 0 && ! empty($validated['customer_id'])) {
                    PointService::redeemPoints($validated['customer_id'], $transaction, $redeemedPoints);
                }

                if (! empty($validated['customer_id'])) {
                    PointService::earnPoints($validated['customer_id'], $transaction, (int) $calculatedTotal);
                }
            });
        } catch (\Throwable $e) {
            return response()->json([
                'message' => $e->getMessage(),
            ], 422);
        }

        $transaction->load(['details', 'paymentMethod:id,name,type', 'user:id,name', 'customer:id,name']);

        return response()->json([
            'message' => 'Transaksi berhasil diselesaikan.',
            'transaction' => $this->formatTransaction($transaction),
        ], 201);
    }

    public function transactions(Request $request): JsonResponse
    {
        $query = Transaction::with(['details', 'paymentMethod:id,name,type', 'user:id,name', 'customer:id,name'])
            ->latest();

        if ($search = trim((string) $request->query('search', ''))) {
            $query->where('transaction_code', 'like', "%{$search}%");
        }

        $paginated = $query->paginate(20);

        $todayQuery = Transaction::whereDate('created_at', today())
            ->where('status', 'completed');

        return response()->json([
            'summary' => [
                'today_revenue' => (float) $todayQuery->sum('total_amount'),
                'today_transactions' => (int) $todayQuery->count(),
                'total_revenue' => (float) Transaction::where('status', 'completed')->sum('total_amount'),
            ],
            'data' => $paginated->getCollection()->map(fn (Transaction $t) => $this->formatTransaction($t))->values(),
            'meta' => [
                'current_page' => $paginated->currentPage(),
                'last_page' => $paginated->lastPage(),
                'total' => $paginated->total(),
            ],
        ]);
    }

    public function showTransaction(Transaction $transaction): JsonResponse
    {
        abort_unless((int) $transaction->tenant_id === (int) tenant_id(), 403);

        $transaction->load(['details', 'paymentMethod:id,name,type', 'user:id,name', 'voidedByUser:id,name', 'customer:id,name']);

        return response()->json([
            'transaction' => $this->formatTransaction($transaction),
        ]);
    }

    /**
     * Membatalkan / Retur (Void) transaksi dengan otorisasi PIN Owner,
     * pengembalian stok atomik (lockForUpdate), dan pencatatan StockMovement.
     */
    public function voidTransaction(Request $request, Transaction $transaction): JsonResponse
    {
        abort_unless((int) $transaction->tenant_id === (int) tenant_id(), 403);

        $validated = $request->validate([
            'reason' => ['required', 'string', 'min:3', 'max:300'],
            'owner_pin' => ['nullable', 'string', 'digits:6'],
        ]);

        $tenant = tenant();
        $user = $request->user();
        $pinHash = $tenant?->settings['owner_pin_hash'] ?? null;

        if (is_string($pinHash) && $pinHash !== '') {
            if (empty($validated['owner_pin']) || ! Hash::check($validated['owner_pin'], $pinHash)) {
                return response()->json([
                    'message' => 'PIN Owner tidak valid. Hubungi pemilik toko untuk otorisasi pembatalan.',
                ], 422);
            }
        } else {
            $isManager = TenantUser::where('user_id', $user->id)
                ->where('tenant_id', $tenant?->id)
                ->whereIn('role', ['owner', 'admin'])
                ->exists();

            if (! $isManager) {
                return response()->json([
                    'message' => 'PIN Owner belum diatur. Minta pemilik toko mengatur PIN di Pengaturan → PIN Keamanan.',
                ], 403);
            }
        }

        $voided = null;
        $alreadyVoided = false;

        DB::transaction(function () use ($transaction, $validated, $user, &$voided, &$alreadyVoided) {
            $locked = Transaction::with('details')
                ->whereKey($transaction->id)
                ->lockForUpdate()
                ->first();

            if (! $locked || in_array($locked->status, ['cancelled', 'voided'], true)) {
                $alreadyVoided = true;

                return;
            }

            foreach ($locked->details as $detail) {
                if (! $detail->product_id || $detail->quantity <= 0) {
                    continue;
                }

                $product = Product::whereKey($detail->product_id)->lockForUpdate()->first();
                if (! $product) {
                    continue;
                }

                $before = (int) $product->stock;
                $after = $before + (int) $detail->quantity;
                $product->update(['stock' => $after]);

                if (! empty($detail->product_variant_id)) {
                    ProductVariant::whereKey($detail->product_variant_id)
                        ->lockForUpdate()
                        ->increment('stock', (int) $detail->quantity);
                }

                StockMovement::create([
                    'product_id' => $product->id,
                    'product_variant_id' => $detail->product_variant_id ?? null,
                    'user_id' => $user->id,
                    'type' => 'in',
                    'quantity' => (int) $detail->quantity,
                    'stock_before' => $before,
                    'stock_after' => $after,
                    'reference_type' => Transaction::class,
                    'reference_id' => $locked->id,
                    'reason' => 'void_return',
                    'notes' => "Void/Retur #{$locked->transaction_code}: ".trim($validated['reason']),
                ]);
            }

            $locked->update([
                'status' => 'cancelled',
                'voided_at' => now(),
                'voided_by' => $user->id,
                'void_reason' => trim($validated['reason']),
            ]);

            $voided = $locked->fresh(['details', 'paymentMethod:id,name,type', 'user:id,name', 'voidedByUser:id,name', 'customer:id,name']);
        });

        if ($alreadyVoided || ! $voided) {
            return response()->json([
                'message' => 'Transaksi ini sudah pernah dibatalkan sebelumnya.',
            ], 422);
        }

        return response()->json([
            'message' => 'Transaksi berhasil dibatalkan dan stok dikembalikan.',
            'transaction' => $this->formatTransaction($voided),
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    private function formatTransaction(Transaction $t): array
    {
        return [
            'id' => $t->id,
            'transaction_code' => $t->transaction_code,
            'subtotal_amount' => (float) $t->subtotal_amount,
            'tax_amount' => (float) $t->tax_amount,
            'discount_amount' => (float) $t->discount_amount,
            'total_amount' => (float) $t->total_amount,
            'paid_amount' => (float) $t->paid_amount,
            'change_amount' => (float) $t->change_amount,
            'order_type' => $t->order_type,
            'status' => $t->status,
            'voided_at' => $t->voided_at?->toIso8601String(),
            'void_reason' => $t->void_reason,
            'voided_by_name' => $t->voidedByUser?->name,
            'payment_method' => $t->paymentMethod ? [
                'id' => $t->paymentMethod->id,
                'name' => $t->paymentMethod->name,
                'type' => $t->paymentMethod->type,
            ] : null,
            'cashier_name' => $t->user?->name ?? '-',
            'customer_name' => $t->customer?->name,
            'created_at' => $t->created_at?->toIso8601String(),
            'items' => $t->details->map(fn ($d) => [
                'product_id' => $d->product_id,
                'product_name' => $d->product_name,
                'variant_name' => $d->variant_name,
                'quantity' => (int) $d->quantity,
                'price' => (float) $d->price,
                'subtotal' => (float) $d->subtotal,
                'notes' => $d->notes,
            ])->values(),
        ];
    }
}
