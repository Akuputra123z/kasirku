<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\StockMovement;
use App\Services\HppService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class CatalogController extends Controller
{
    private static ?bool $hasUnitCol = null;

    private static function hasUnitColumn(): bool
    {
        return self::$hasUnitCol ??= Schema::hasColumn('products', 'unit');
    }

    public function index(): JsonResponse
    {
        $canViewHpp = HppService::canViewHpp(request()->user());
        $products = Product::with([
            'category:id,name',
            'brand:id,name',
            'variants:id,product_id,name,sku,additional_price,stock',
        ])
            ->orderByDesc('updated_at')
            ->get()
            ->map(fn (Product $p) => $this->formatProduct($p, $canViewHpp))
            ->values();

        $categories = Category::withCount('products')
            ->orderBy('name')
            ->get()
            ->map(fn (Category $c) => $this->formatCategory($c))
            ->values();

        $brands = Brand::withCount('products')
            ->orderBy('name')
            ->get()
            ->map(fn (Brand $b) => $this->formatBrand($b))
            ->values();

        return response()->json([
            'products' => $products,
            'categories' => $categories,
            'brands' => $brands,
        ]);
    }

    public function showProduct(Request $request, Product $product): JsonResponse
    {
        $tenantId = tenant_id();
        if ((int) $product->tenant_id !== (int) $tenantId) {
            abort(404);
        }

        $canViewHpp = HppService::canViewHpp($request->user());
        $product->load([
            'category:id,name',
            'brand:id,name',
            'variants:id,product_id,name,sku,additional_price,stock',
        ]);

        $movements = StockMovement::with('user:id,name')
            ->where('tenant_id', $tenantId)
            ->where('product_id', $product->id)
            ->latest('id')
            ->limit(10)
            ->get()
            ->map(fn (StockMovement $m) => [
                'id' => $m->id,
                'type' => $m->type,
                'quantity' => (int) $m->quantity,
                'stock_before' => (int) $m->stock_before,
                'stock_after' => (int) $m->stock_after,
                'reason' => $m->reason ?? '',
                'notes' => $m->notes ?? '',
                'user_name' => $m->user?->name ?? 'Sistem',
                'created_at' => $m->created_at?->toIso8601String(),
            ])
            ->values();

        return response()->json([
            'can_view_hpp' => $canViewHpp,
            'product' => $this->formatProduct($product, $canViewHpp),
            'stock_movements' => $movements,
        ]);
    }

    public function storeProduct(Request $request): JsonResponse
    {
        $tenantId = tenant_id();
        $variantsInput = $this->parseVariantsInput($request->input('variants'));
        if ($variantsInput !== null) {
            $request->merge(['variants' => $variantsInput]);
        }

        $validated = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:160'],
            'sku' => [
                'nullable',
                'string',
                'max:80',
                Rule::unique('products', 'sku')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at'),
            ],
            'barcode' => [
                'nullable',
                'string',
                'max:80',
                Rule::unique('products', 'barcode')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at'),
            ],
            'price' => ['required', 'numeric', 'min:0'],
            'cost_price' => ['nullable', 'numeric', 'min:0'],
            'stock' => ['required', 'integer', 'min:0'],
            'unit' => ['nullable', 'string', 'max:30'],
            'category_id' => [
                'nullable',
                'integer',
                Rule::exists('categories', 'id')->where('tenant_id', $tenantId)->whereNull('deleted_at'),
            ],
            'brand_id' => [
                'nullable',
                'integer',
                Rule::exists('brands', 'id')->where('tenant_id', $tenantId)->whereNull('deleted_at'),
            ],
            'description' => ['nullable', 'string', 'max:1000'],
            'status' => ['nullable', Rule::in(['active', 'inactive'])],
            'image' => ['nullable', 'image', 'max:5120'],
            'variants' => ['nullable', 'array', 'max:50'],
            'variants.*.name' => ['required_with:variants', 'string', 'min:1', 'max:100'],
            'variants.*.additional_price' => ['nullable', 'numeric', 'min:0'],
            'variants.*.stock' => ['nullable', 'integer', 'min:0'],
            'variants.*.sku' => ['nullable', 'string', 'max:80'],
        ]);

        $sku = trim((string) ($validated['sku'] ?? ''));
        if ($sku === '') {
            $sku = $this->generateUniqueSku($validated['name'], $tenantId);
        }

        $imagePath = null;
        if ($request->hasFile('image')) {
            $imagePath = $request->file('image')->store("products/{$tenantId}", 'public');
        }

        $variantsList = $validated['variants'] ?? [];
        $resolvedStock = count($variantsList) > 0
            ? (int) collect($variantsList)->sum(fn ($v) => (int) ($v['stock'] ?? 0))
            : (int) $validated['stock'];

        $barcode = $this->nullableTrim($validated['barcode'] ?? null);
        if ($barcode !== null) {
            Product::onlyTrashed()
                ->where('tenant_id', $tenantId)
                ->where('barcode', $barcode)
                ->update(['barcode' => null]);
        }

        $productData = [
            'tenant_id' => $tenantId,
            'name' => trim($validated['name']),
            'sku' => $sku,
            'barcode' => $barcode,
            'price' => (float) $validated['price'],
            'cost_price' => (float) ($validated['cost_price'] ?? 0),
            'stock' => $resolvedStock,
            'category_id' => $validated['category_id'] ?? null,
            'brand_id' => $validated['brand_id'] ?? null,
            'description' => $this->nullableTrim($validated['description'] ?? null),
            'status' => $validated['status'] ?? 'active',
            'image' => $imagePath,
        ];
        if (self::hasUnitColumn()) {
            $unit = trim((string) ($validated['unit'] ?? ''));
            $productData['unit'] = $unit !== '' ? $unit : 'pcs';
        }

        $product = DB::transaction(function () use ($productData, $variantsList, $tenantId) {
            $created = Product::create($productData);
            $this->syncVariants($created, $variantsList, $tenantId);

            return $created;
        });

        $product->load([
            'category:id,name',
            'brand:id,name',
            'variants:id,product_id,name,sku,additional_price,stock',
        ]);

        return response()->json([
            'message' => 'Produk berhasil ditambahkan.',
            'product' => $this->formatProduct($product, HppService::canViewHpp($request->user())),
        ], 201);
    }

    public function updateProduct(Request $request, Product $product): JsonResponse
    {
        $tenantId = tenant_id();
        if ((int) $product->tenant_id !== (int) $tenantId) {
            abort(404);
        }

        $hasVariantsPayload = $request->has('variants');
        $variantsInput = $this->parseVariantsInput($request->input('variants'));
        if ($variantsInput !== null) {
            $request->merge(['variants' => $variantsInput]);
        }

        $validated = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:160'],
            'sku' => [
                'nullable',
                'string',
                'max:80',
                Rule::unique('products', 'sku')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at')
                    ->ignore($product->id),
            ],
            'barcode' => [
                'nullable',
                'string',
                'max:80',
                Rule::unique('products', 'barcode')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at')
                    ->ignore($product->id),
            ],
            'price' => ['required', 'numeric', 'min:0'],
            'cost_price' => ['nullable', 'numeric', 'min:0'],
            'stock' => ['required', 'integer', 'min:0'],
            'unit' => ['nullable', 'string', 'max:30'],
            'category_id' => [
                'nullable',
                'integer',
                Rule::exists('categories', 'id')->where('tenant_id', $tenantId)->whereNull('deleted_at'),
            ],
            'brand_id' => [
                'nullable',
                'integer',
                Rule::exists('brands', 'id')->where('tenant_id', $tenantId)->whereNull('deleted_at'),
            ],
            'description' => ['nullable', 'string', 'max:1000'],
            'status' => ['nullable', Rule::in(['active', 'inactive'])],
            'image' => ['nullable', 'image', 'max:5120'],
            'remove_image' => ['nullable', 'boolean'],
            'variants' => ['nullable', 'array', 'max:50'],
            'variants.*.id' => ['nullable', 'integer'],
            'variants.*.name' => ['required_with:variants', 'string', 'min:1', 'max:100'],
            'variants.*.additional_price' => ['nullable', 'numeric', 'min:0'],
            'variants.*.stock' => ['nullable', 'integer', 'min:0'],
            'variants.*.sku' => ['nullable', 'string', 'max:80'],
        ]);

        $sku = trim((string) ($validated['sku'] ?? ''));
        $imagePath = $product->image;

        if ($request->hasFile('image')) {
            $this->deleteLocalImage($product->image);
            $imagePath = $request->file('image')->store("products/{$tenantId}", 'public');
        } elseif ($request->boolean('remove_image')) {
            $this->deleteLocalImage($product->image);
            $imagePath = null;
        }

        $variantsList = $validated['variants'] ?? [];
        $resolvedStock = ($hasVariantsPayload && count($variantsList) > 0)
            ? (int) collect($variantsList)->sum(fn ($v) => (int) ($v['stock'] ?? 0))
            : (int) $validated['stock'];

        $barcode = $this->nullableTrim($validated['barcode'] ?? null);
        if ($barcode !== null) {
            Product::onlyTrashed()
                ->where('tenant_id', $tenantId)
                ->where('barcode', $barcode)
                ->update(['barcode' => null]);
        }

        $updateData = [
            'name' => trim($validated['name']),
            'sku' => $sku !== '' ? $sku : $product->sku,
            'barcode' => $barcode,
            'price' => (float) $validated['price'],
            'cost_price' => (float) ($validated['cost_price'] ?? 0),
            'stock' => $resolvedStock,
            'category_id' => $validated['category_id'] ?? null,
            'brand_id' => $validated['brand_id'] ?? null,
            'description' => $this->nullableTrim($validated['description'] ?? null),
            'status' => $validated['status'] ?? $product->status,
            'image' => $imagePath,
        ];
        if (self::hasUnitColumn() && array_key_exists('unit', $validated)) {
            $unit = trim((string) ($validated['unit'] ?? ''));
            $updateData['unit'] = $unit !== '' ? $unit : 'pcs';
        }

        DB::transaction(function () use ($product, $updateData, $hasVariantsPayload, $variantsList, $tenantId) {
            $product->update($updateData);
            if ($hasVariantsPayload) {
                $this->syncVariants($product, $variantsList, $tenantId);
            }
        });

        $product->load([
            'category:id,name',
            'brand:id,name',
            'variants:id,product_id,name,sku,additional_price,stock',
        ]);

        return response()->json([
            'message' => 'Produk berhasil diperbarui.',
            'product' => $this->formatProduct($product, HppService::canViewHpp($request->user())),
        ]);
    }

    public function destroyProduct(Product $product): JsonResponse
    {
        if ((int) $product->tenant_id !== (int) tenant_id()) {
            abort(404);
        }

        $product->delete();

        return response()->json([
            'message' => 'Produk berhasil dihapus.',
        ]);
    }

    public function storeCategory(Request $request): JsonResponse
    {
        $tenantId = tenant_id();
        $validated = $request->validate([
            'name' => [
                'required',
                'string',
                'min:2',
                'max:100',
                Rule::unique('categories', 'name')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at'),
            ],
            'description' => ['nullable', 'string', 'max:500'],
        ]);

        $category = Category::create([
            'tenant_id' => $tenantId,
            'name' => trim($validated['name']),
            'description' => $this->nullableTrim($validated['description'] ?? null),
        ]);
        $category->loadCount('products');

        return response()->json([
            'message' => 'Kategori berhasil ditambahkan.',
            'category' => $this->formatCategory($category),
        ], 201);
    }

    public function updateCategory(Request $request, Category $category): JsonResponse
    {
        $tenantId = tenant_id();
        if ((int) $category->tenant_id !== (int) $tenantId) {
            abort(404);
        }

        $validated = $request->validate([
            'name' => [
                'required',
                'string',
                'min:2',
                'max:100',
                Rule::unique('categories', 'name')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at')
                    ->ignore($category->id),
            ],
            'description' => ['nullable', 'string', 'max:500'],
        ]);

        $category->update([
            'name' => trim($validated['name']),
            'description' => $this->nullableTrim($validated['description'] ?? null),
        ]);
        $category->loadCount('products');

        return response()->json([
            'message' => 'Kategori berhasil diperbarui.',
            'category' => $this->formatCategory($category),
        ]);
    }

    public function destroyCategory(Category $category): JsonResponse
    {
        if ((int) $category->tenant_id !== (int) tenant_id()) {
            abort(404);
        }

        $category->delete();

        return response()->json([
            'message' => 'Kategori berhasil dihapus.',
        ]);
    }

    public function storeBrand(Request $request): JsonResponse
    {
        $tenantId = tenant_id();
        $validated = $request->validate([
            'name' => [
                'required',
                'string',
                'min:2',
                'max:100',
                Rule::unique('brands', 'name')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at'),
            ],
            'description' => ['nullable', 'string', 'max:500'],
        ]);

        $brand = Brand::create([
            'tenant_id' => $tenantId,
            'name' => trim($validated['name']),
            'description' => $this->nullableTrim($validated['description'] ?? null),
        ]);
        $brand->loadCount('products');

        return response()->json([
            'message' => 'Brand berhasil ditambahkan.',
            'brand' => $this->formatBrand($brand),
        ], 201);
    }

    public function updateBrand(Request $request, Brand $brand): JsonResponse
    {
        $tenantId = tenant_id();
        if ((int) $brand->tenant_id !== (int) $tenantId) {
            abort(404);
        }

        $validated = $request->validate([
            'name' => [
                'required',
                'string',
                'min:2',
                'max:100',
                Rule::unique('brands', 'name')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at')
                    ->ignore($brand->id),
            ],
            'description' => ['nullable', 'string', 'max:500'],
        ]);

        $brand->update([
            'name' => trim($validated['name']),
            'description' => $this->nullableTrim($validated['description'] ?? null),
        ]);
        $brand->loadCount('products');

        return response()->json([
            'message' => 'Brand berhasil diperbarui.',
            'brand' => $this->formatBrand($brand),
        ]);
    }

    public function destroyBrand(Brand $brand): JsonResponse
    {
        if ((int) $brand->tenant_id !== (int) tenant_id()) {
            abort(404);
        }

        $brand->delete();

        return response()->json([
            'message' => 'Brand berhasil dihapus.',
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    /**
     * @return array<int, array<string, mixed>>|null
     */
    private function parseVariantsInput(mixed $raw): ?array
    {
        if ($raw === null) {
            return null;
        }
        $list = null;
        if (is_array($raw)) {
            $list = $raw;
        } elseif (is_string($raw)) {
            $trimmed = trim($raw);
            if ($trimmed === '') {
                return [];
            }
            $decoded = json_decode($trimmed, true);
            $list = is_array($decoded) ? $decoded : null;
        }

        if ($list === null) {
            return null;
        }

        $normalized = [];
        foreach ($list as $v) {
            if (! is_array($v)) {
                continue;
            }
            $name = trim((string) ($v['name'] ?? ''));
            if ($name === '') {
                continue;
            }
            $normalized[] = [
                'id' => isset($v['id']) && $v['id'] !== '' && $v['id'] !== 'null' ? (int) $v['id'] : null,
                'name' => $name,
                'additional_price' => ($v['additional_price'] ?? '') !== '' ? (float) $v['additional_price'] : 0.0,
                'stock' => ($v['stock'] ?? '') !== '' ? (int) $v['stock'] : 0,
                'sku' => isset($v['sku']) && trim((string) $v['sku']) !== '' ? trim((string) $v['sku']) : null,
            ];
        }

        return $normalized;
    }

    /**
     * @param  array<int, array<string, mixed>>  $variantsList
     */
    private function syncVariants(Product $product, array $variantsList, ?int $tenantId): void
    {
        $keptIds = [];
        foreach ($variantsList as $v) {
            $name = trim((string) ($v['name'] ?? ''));
            if ($name === '') {
                continue;
            }
            $payload = [
                'tenant_id' => $tenantId ?? $product->tenant_id,
                'product_id' => $product->id,
                'name' => $name,
                'additional_price' => (float) ($v['additional_price'] ?? 0),
                'stock' => (int) ($v['stock'] ?? 0),
                'weight' => 0,
                'sku' => $this->nullableTrim($v['sku'] ?? null),
            ];
            $existingId = isset($v['id']) ? (int) $v['id'] : null;
            if ($existingId) {
                $variant = ProductVariant::where('id', $existingId)
                    ->where('product_id', $product->id)
                    ->first();
                if ($variant) {
                    $variant->update($payload);
                    $keptIds[] = $variant->id;

                    continue;
                }
            }
            $created = ProductVariant::create($payload);
            $keptIds[] = $created->id;
        }

        ProductVariant::where('product_id', $product->id)
            ->when(count($keptIds) > 0, fn ($q) => $q->whereNotIn('id', $keptIds))
            ->delete();
    }

    private function formatProduct(Product $p, bool $canViewHpp = true): array
    {
        return [
            'id' => $p->id,
            'sku' => $p->sku,
            'barcode' => $p->barcode,
            'name' => $p->name,
            'description' => $p->description ?? '',
            'price' => (float) $p->price,
            'cost_price' => $canViewHpp ? (float) ($p->cost_price ?? 0) : 0.0,
            'stock' => (int) $p->stock,
            'unit' => self::hasUnitColumn() ? ($p->unit ?: 'pcs') : 'pcs',
            'category_id' => $p->category_id,
            'category_name' => $p->category?->name ?? 'Tanpa Kategori',
            'brand_id' => $p->brand_id,
            'brand_name' => $p->brand?->name ?? 'Tanpa Brand',
            'status' => $p->status ?? 'active',
            'image_url' => $p->image_url
                ? (str_starts_with($p->image_url, 'http') ? $p->image_url : url($p->image_url))
                : null,
            'variants' => $p->relationLoaded('variants')
                ? $p->variants->map(fn (ProductVariant $v) => [
                    'id' => $v->id,
                    'name' => $v->name,
                    'sku' => $v->sku,
                    'additional_price' => (float) $v->additional_price,
                    'stock' => (int) $v->stock,
                ])->values()->all()
                : [],
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function formatCategory(Category $c): array
    {
        return [
            'id' => $c->id,
            'name' => $c->name,
            'description' => $c->description ?? '',
            'products_count' => (int) ($c->products_count ?? 0),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function formatBrand(Brand $b): array
    {
        return [
            'id' => $b->id,
            'name' => $b->name,
            'description' => $b->description ?? '',
            'products_count' => (int) ($b->products_count ?? 0),
        ];
    }

    private function deleteLocalImage(?string $path): void
    {
        if (! $path || str_starts_with($path, 'http://') || str_starts_with($path, 'https://')) {
            return;
        }

        Storage::disk('public')->delete($path);
    }

    private function nullableTrim(?string $value): ?string
    {
        if ($value === null) {
            return null;
        }
        $trimmed = trim($value);

        return $trimmed === '' ? null : $trimmed;
    }

    private function generateUniqueSku(string $name, ?int $tenantId): string
    {
        $prefix = strtoupper(substr(preg_replace('/[^A-Za-z0-9]/', '', Str::ascii($name)) ?: 'PRD', 0, 3));
        $prefix = str_pad($prefix, 3, 'X');

        do {
            $candidate = $prefix.'-'.strtoupper(Str::random(5));
        } while (
            Product::withTrashed()
                ->where('tenant_id', $tenantId)
                ->where('sku', $candidate)
                ->exists()
        );

        return $candidate;
    }
}
