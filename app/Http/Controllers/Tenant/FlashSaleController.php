<?php

namespace App\Http\Controllers\Tenant;

use App\Http\Controllers\Controller;
use App\Models\FlashSale;
use App\Models\FlashSaleItem;
use App\Models\Product;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Inertia\Inertia;
use Inertia\Response;

class FlashSaleController extends Controller
{
    public function index(): Response
    {
        $tenantId = tenant_id();

        // 1. Fetch central/global events (where starts_at is not ended yet, or recently ended)
        $events = FlashSale::query()
            ->where('is_published', true)
            ->where('ends_at', '>', now()->subDays(1))
            ->orderBy('starts_at', 'asc')
            ->get()
            ->map(function ($event) {
                $status = 'ended';
                if ($event->starts_at->isFuture()) {
                    $status = 'upcoming';
                } elseif ($event->ends_at->isFuture()) {
                    $status = 'active';
                }

                return [
                    'id' => $event->id,
                    'name' => $event->name,
                    'description' => $event->description,
                    'starts_at' => $event->starts_at->toIso8601String(),
                    'ends_at' => $event->ends_at->toIso8601String(),
                    'status' => $status,
                ];
            });

        // 2. Fetch tenant's registered products in any of these events
        $registeredItems = FlashSaleItem::query()
            ->with(['product:id,name,price,image', 'flashSale:id,name,starts_at,ends_at'])
            ->where('tenant_id', $tenantId)
            ->orderBy('created_at', 'desc')
            ->get()
            ->map(fn ($item) => [
                'id' => $item->id,
                'flash_sale_id' => $item->flash_sale_id,
                'flash_sale_name' => $item->flashSale->name,
                'product_id' => $item->product_id,
                'product_name' => $item->product->name,
                'original_price' => $item->product->price,
                'flash_price' => $item->flash_price,
                'stock_limit' => $item->stock_limit,
                'sold_count' => $item->sold_count,
                'max_per_customer' => $item->max_per_customer,
                'event_status' => $item->flashSale->ends_at->isPast() ? 'ended' : ($item->flashSale->starts_at->isFuture() ? 'upcoming' : 'active'),
            ]);

        // 3. Fetch active online products eligible for flash sale registration
        $eligibleProducts = Product::query()
            ->where('tenant_id', $tenantId)
            ->where('status', 'active')
            ->where('visible_online', true)
            ->get(['id', 'name', 'price'])
            ->map(fn ($p) => [
                'id' => $p->id,
                'name' => $p->name,
                'price' => $p->price,
            ]);

        return Inertia::render('tenant/flash-sales/index', [
            'events' => $events,
            'registeredItems' => $registeredItems,
            'eligibleProducts' => $eligibleProducts,
        ]);
    }

    public function registerItem(Request $request): RedirectResponse
    {
        $tenantId = tenant_id();

        $validated = $request->validate([
            'flash_sale_id' => 'required|exists:flash_sales,id',
            'product_id' => 'required|exists:products,id',
            'flash_price' => 'required|numeric|min:0',
            'stock_limit' => 'required|integer|min:1',
            'max_per_customer' => 'required|integer|min:1',
        ]);

        $event = FlashSale::findOrFail($validated['flash_sale_id']);

        // Check if event has ended
        if ($event->ends_at->isPast()) {
            return back()->withErrors(['flash_sale_id' => 'Event flash sale ini telah berakhir.']);
        }

        // Verify product belongs to current tenant and is eligible
        $product = Product::query()
            ->where('tenant_id', $tenantId)
            ->whereKey($validated['product_id'])
            ->first();

        if (!$product) {
            return back()->withErrors(['product_id' => 'Produk tidak valid atau tidak dimiliki oleh toko Anda.']);
        }

        if (!$product->visible_online || $product->status !== 'active') {
            return back()->withErrors(['product_id' => 'Produk harus aktif dan terpublikasi online di marketplace.']);
        }

        if ($validated['flash_price'] >= $product->price) {
            return back()->withErrors(['flash_price' => 'Harga flash sale harus lebih rendah dari harga reguler produk.']);
        }

        // Check unique constraint
        $exists = FlashSaleItem::query()
            ->where('flash_sale_id', $validated['flash_sale_id'])
            ->where('product_id', $validated['product_id'])
            ->exists();

        if ($exists) {
            return back()->withErrors(['product_id' => 'Produk ini sudah terdaftar dalam event flash sale ini.']);
        }

        FlashSaleItem::create([
            'tenant_id' => $tenantId,
            'flash_sale_id' => $validated['flash_sale_id'],
            'product_id' => $validated['product_id'],
            'flash_price' => $validated['flash_price'],
            'stock_limit' => $validated['stock_limit'],
            'sold_count' => 0,
            'max_per_customer' => $validated['max_per_customer'],
        ]);

        return back()->with('success', 'Produk berhasil didaftarkan ke event Flash Sale.');
    }

    public function removeItem(int $id): RedirectResponse
    {
        $tenantId = tenant_id();
        $item = FlashSaleItem::query()
            ->where('tenant_id', $tenantId)
            ->findOrFail($id);

        // Optional check: restrict deletion of active/ended flash sale products
        if ($item->flashSale->starts_at->isPast() && $item->sold_count > 0) {
            return back()->withErrors(['error' => 'Tidak dapat membatalkan keikutsertaan produk yang sudah mulai terjual.']);
        }

        $item->delete();

        return back()->with('success', 'Pendaftaran produk berhasil dibatalkan.');
    }
}
