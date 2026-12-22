<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\PpobProduct;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Services\DigiflazzService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;

class PpobController extends Controller
{
    public function settings(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $cfg = is_array($tenant->settings['digiflazz'] ?? null)
            ? $tenant->settings['digiflazz']
            : [];
        $configured = ! empty($cfg['username']) && ! empty($cfg['api_key_encrypted']);
        $balance = null;
        $balanceError = null;

        if ($configured && $request->boolean('with_balance', true)) {
            $service = DigiflazzService::forTenant($tenant);
            if ($service) {
                $res = $service->checkBalance();
                if (is_array($res) && array_key_exists('deposit', $res)) {
                    $balance = (float) $res['deposit'];
                } else {
                    $balanceError = $res['message'] ?? 'Gagal mengecek saldo Digiflazz.';
                }
            }
        }

        return response()->json([
            'configured' => $configured,
            'username' => $cfg['username'] ?? '',
            'is_development' => (bool) ($cfg['is_development'] ?? true),
            'markup_amount' => (int) ($cfg['markup_amount'] ?? 1500),
            'pln_inquiry_sku' => (string) ($cfg['pln_inquiry_sku'] ?? ''),
            'can_manage' => $this->isManager($request->user()->id, $tenant->id),
            'balance' => $balance,
            'balance_error' => $balanceError,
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
                'message' => 'Hanya pemilik atau admin toko yang dapat mengatur akun Digiflazz.',
            ], 403);
        }

        $existingCfg = is_array($tenant->settings['digiflazz'] ?? null)
            ? $tenant->settings['digiflazz']
            : [];

        $validated = $request->validate([
            'username' => ['required', 'string', 'min:3', 'max:100'],
            'api_key' => [
                empty($existingCfg['api_key_encrypted']) ? 'required' : 'nullable',
                'string',
                'min:6',
                'max:255',
            ],
            'is_development' => ['required', 'boolean'],
            'markup_amount' => ['nullable', 'integer', 'min:0', 'max:500000'],
            'pln_inquiry_sku' => ['nullable', 'string', 'max:50'],
        ]);

        $plainApiKey = trim((string) ($validated['api_key'] ?? ''));
        $encryptedKey = $plainApiKey !== ''
            ? Crypt::encryptString($plainApiKey)
            : ($existingCfg['api_key_encrypted'] ?? '');

        $settings = is_array($tenant->settings) ? $tenant->settings : [];
        $settings['digiflazz'] = [
            'username' => trim($validated['username']),
            'api_key_encrypted' => $encryptedKey,
            'is_development' => (bool) $validated['is_development'],
            'markup_amount' => (int) ($validated['markup_amount'] ?? ($existingCfg['markup_amount'] ?? 1500)),
            'pln_inquiry_sku' => trim((string) ($validated['pln_inquiry_sku'] ?? ($existingCfg['pln_inquiry_sku'] ?? ''))),
        ];

        $tenant->update(['settings' => $settings]);
        $tenant->refresh();

        $balance = null;
        $balanceMessage = null;
        $service = DigiflazzService::forTenant($tenant);
        if ($service) {
            $res = $service->checkBalance();
            if (is_array($res) && array_key_exists('deposit', $res)) {
                $balance = (float) $res['deposit'];
            } else {
                $balanceMessage = $res['message'] ?? null;
            }
        }

        return response()->json([
            'message' => $balance !== null
                ? 'Pengaturan Digiflazz disimpan dan koneksi berhasil!'
                : 'Pengaturan Digiflazz disimpan.'.($balanceMessage ? " ({$balanceMessage})" : ''),
            'configured' => true,
            'username' => $settings['digiflazz']['username'],
            'is_development' => $settings['digiflazz']['is_development'],
            'markup_amount' => $settings['digiflazz']['markup_amount'],
            'balance' => $balance,
        ]);
    }

    public function sync(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $service = DigiflazzService::forTenant($tenant);
        if (! $service) {
            return response()->json([
                'message' => 'Akun Digiflazz toko belum diatur. Silakan isi Username & API Key terlebih dahulu.',
            ], 422);
        }

        $result = $service->syncPriceList();

        if (($result['synced'] ?? 0) === 0) {
            return response()->json([
                'message' => 'Gagal sinkronisasi daftar harga Digiflazz. Periksa Username, API Key, dan whitelist IP server di dashboard Digiflazz.',
                'synced' => 0,
            ], 502);
        }

        return response()->json([
            'message' => 'Berhasil menyinkronkan '.$result['synced'].' produk Digiflazz.',
            'synced' => $result['synced'],
        ]);
    }

    public function products(Request $request): JsonResponse
    {
        $tenant = tenant();
        $markup = (int) ($tenant?->settings['digiflazz']['markup_amount'] ?? 1500);

        $category = trim((string) $request->query('category', ''));
        $brand = trim((string) $request->query('brand', ''));
        $search = trim((string) $request->query('search', ''));

        $categories = PpobProduct::active()
            ->select('category')
            ->distinct()
            ->orderBy('category')
            ->pluck('category')
            ->values();

        $query = PpobProduct::active();

        if ($category !== '' && strtolower($category) !== 'semua') {
            $query->whereRaw('LOWER(category) = ?', [strtolower($category)]);
        }

        if ($brand !== '' && strtolower($brand) !== 'semua') {
            $query->whereRaw('LOWER(brand) = ?', [strtolower($brand)]);
        }

        if ($search !== '') {
            $query->where(function ($q) use ($search) {
                $q->where('product_name', 'like', "%{$search}%")
                    ->orWhere('brand', 'like', "%{$search}%")
                    ->orWhere('buyer_sku_code', 'like', "%{$search}%");
            });
        }

        $products = $query
            ->orderBy('seller_price')
            ->limit(250)
            ->get()
            ->map(function (PpobProduct $p) use ($markup) {
                $sellingPrice = (float) ($p->seller_price + $markup);

                return [
                    'id' => $p->id,
                    'buyer_sku_code' => $p->buyer_sku_code,
                    'product_name' => $p->product_name,
                    'category' => $p->category,
                    'brand' => $p->brand,
                    'type' => $p->type,
                    'seller_price' => (float) $p->seller_price,
                    'selling_price' => $sellingPrice,
                    'markup' => (float) $markup,
                    'description' => $p->description ?? '',
                ];
            })
            ->values();

        $brands = PpobProduct::active()
            ->when(
                $category !== '' && strtolower($category) !== 'semua',
                fn ($q) => $q->whereRaw('LOWER(category) = ?', [strtolower($category)])
            )
            ->select('brand')
            ->distinct()
            ->orderBy('brand')
            ->pluck('brand')
            ->values();

        return response()->json([
            'categories' => $categories,
            'brands' => $brands,
            'markup_amount' => $markup,
            'products' => $products,
        ]);
    }

    public function inquiryPln(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $validated = $request->validate([
            'customer_no' => ['required', 'string', 'min:6', 'max:30'],
        ]);

        $service = DigiflazzService::forTenant($tenant);
        if (! $service) {
            return response()->json([
                'message' => 'Akun Digiflazz toko belum diatur.',
            ], 422);
        }

        $res = $service->inquiry(trim($validated['customer_no']), 'pln');
        if (! is_array($res)) {
            return response()->json([
                'message' => 'Gagal mengecek ID Pelanggan PLN.',
            ], 502);
        }

        return response()->json([
            'customer_no' => $res['customer_no'] ?? trim($validated['customer_no']),
            'customer_name' => $res['name'] ?? null,
            'segment_power' => $res['segment_power'] ?? null,
            'status' => $res['status'] ?? null,
            'message' => $res['message'] ?? null,
        ]);
    }

    public function purchase(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $service = DigiflazzService::forTenant($tenant);
        if (! $service) {
            return response()->json([
                'message' => 'Akun Digiflazz toko belum diatur. Silakan atur Username & API Key terlebih dahulu.',
            ], 422);
        }

        $validated = $request->validate([
            'buyer_sku_code' => ['required', 'string', 'exists:ppob_products,buyer_sku_code'],
            'customer_no' => ['required', 'string', 'min:6', 'max:30'],
            'customer_name' => ['nullable', 'string', 'max:120'],
            'selling_price' => ['nullable', 'numeric', 'min:0'],
            'payment_method' => ['nullable', 'string', 'max:50'],
        ]);

        $product = PpobProduct::active()
            ->where('buyer_sku_code', $validated['buyer_sku_code'])
            ->first();

        if (! $product) {
            return response()->json([
                'message' => 'Produk PPOB tidak aktif atau tidak ditemukan.',
            ], 404);
        }

        $defaultMarkup = (int) ($tenant->settings['digiflazz']['markup_amount'] ?? 1500);
        $sellerPrice = (float) $product->seller_price;
        $sellingPrice = isset($validated['selling_price']) && (float) $validated['selling_price'] >= $sellerPrice
            ? (float) $validated['selling_price']
            : $sellerPrice + $defaultMarkup;
        $markup = max(0, $sellingPrice - $sellerPrice);

        $customerNo = preg_replace('/\s+/', '', trim($validated['customer_no']));
        $orderNumber = 'PPOB-'.now()->format('YmdHis').'-'.strtoupper(substr(bin2hex(random_bytes(3)), 0, 6));
        $refId = 'DF-'.$tenant->id.'-'.now()->format('YmdHis').'-'.strtoupper(substr(bin2hex(random_bytes(3)), 0, 6));

        $order = DB::transaction(function () use (
            $tenant,
            $request,
            $product,
            $customerNo,
            $validated,
            $orderNumber,
            $refId,
            $sellerPrice,
            $sellingPrice,
            $markup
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
                'recipient_name' => $validated['customer_name'] ?? $customerNo,
                'recipient_phone' => $customerNo,
                'customer_phone' => $customerNo,
                'digiflazz_ref_id' => $refId,
                'digiflazz_status' => 'Pending',
                'ppob_category' => $product->category,
                'ppob_brand' => $product->brand,
                'ppob_buyer_sku_code' => $product->buyer_sku_code,
                'ppob_customer_name' => $validated['customer_name'] ?? null,
                'ppob_seller_price' => $sellerPrice,
                'ppob_markup' => $markup,
            ]);

            OrderItem::create([
                'order_id' => $order->id,
                'product_id' => null,
                'product_name' => $product->product_name,
                'price' => $sellingPrice,
                'quantity' => 1,
                'subtotal' => $sellingPrice,
            ]);

            return $order;
        });

        // Call Digiflazz topUp API immediately.
        $df = $service->topUp($customerNo, $product->buyer_sku_code, $refId);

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

        $order->refresh()->load('items');

        $httpCode = strtolower((string) $order->digiflazz_status) === 'gagal' ? 422 : 201;

        return response()->json([
            'message' => strtolower((string) $order->digiflazz_status) === 'sukses'
                ? 'Transaksi PPOB berhasil!'
                : (strtolower((string) $order->digiflazz_status) === 'gagal'
                    ? ($order->digiflazz_message ?: 'Transaksi gagal diproses Digiflazz.')
                    : 'Transaksi sedang diproses Digiflazz (Pending).'),
            'transaction' => $this->formatOrder($order),
        ], $httpCode);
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

        $service = DigiflazzService::forTenant($tenant);
        if (! $service || ! $order->digiflazz_ref_id) {
            return response()->json([
                'message' => 'Akun Digiflazz belum dikonfigurasi.',
            ], 422);
        }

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
        }

        $order->refresh()->load('items');

        return response()->json([
            'message' => 'Status transaksi diperbarui: '.($order->digiflazz_status ?? 'Pending'),
            'transaction' => $this->formatOrder($order),
        ]);
    }

    private function isManager(int $userId, int $tenantId): bool
    {
        return TenantUser::where('user_id', $userId)
            ->where('tenant_id', $tenantId)
            ->whereIn('role', ['owner', 'admin'])
            ->exists();
    }

    private function formatOrder(Order $o): array
    {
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
            'seller_price' => (float) ($o->ppob_seller_price ?? 0),
            'selling_price' => (float) $o->total,
            'markup' => (float) ($o->ppob_markup ?? 0),
            'payment_method' => $o->payment_method ?? 'Tunai',
            'digiflazz_status' => $o->digiflazz_status ?? 'Pending',
            'digiflazz_sn' => $o->digiflazz_sn,
            'digiflazz_message' => $o->digiflazz_message,
            'created_at' => $o->created_at?->toIso8601String(),
        ];
    }
}
