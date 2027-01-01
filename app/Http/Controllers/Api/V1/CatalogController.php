<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class CatalogController extends Controller
{
    public function index(): JsonResponse
    {
        $canViewHpp = \App\Services\HppService::canViewHpp(request()->user());
        $products = Product::with(['category:id,name', 'brand:id,name'])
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

    public function storeProduct(Request $request): JsonResponse
    {
        $tenantId = tenant_id();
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
            'barcode' => ['nullable', 'string', 'max:80'],
            'price' => ['required', 'numeric', 'min:0'],
            'cost_price' => ['nullable', 'numeric', 'min:0'],
            'stock' => ['required', 'integer', 'min:0'],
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
        ]);

        $sku = trim((string) ($validated['sku'] ?? ''));
        if ($sku === '') {
            $sku = $this->generateUniqueSku($validated['name'], $tenantId);
        }

        $imagePath = null;
        if ($request->hasFile('image')) {
            $imagePath = $request->file('image')->store("products/{$tenantId}", 'public');
        }

        $product = Product::create([
            'tenant_id' => $tenantId,
            'name' => trim($validated['name']),
            'sku' => $sku,
            'barcode' => $this->nullableTrim($validated['barcode'] ?? null),
            'price' => (float) $validated['price'],
            'cost_price' => (float) ($validated['cost_price'] ?? 0),
            'stock' => (int) $validated['stock'],
            'category_id' => $validated['category_id'] ?? null,
            'brand_id' => $validated['brand_id'] ?? null,
            'description' => $this->nullableTrim($validated['description'] ?? null),
            'status' => $validated['status'] ?? 'active',
            'image' => $imagePath,
        ]);

        $product->load(['category:id,name', 'brand:id,name']);

        return response()->json([
            'message' => 'Produk berhasil ditambahkan.',
            'product' => $this->formatProduct($product),
        ], 201);
    }

    public function updateProduct(Request $request, Product $product): JsonResponse
    {
        $tenantId = tenant_id();
        if ((int) $product->tenant_id !== (int) $tenantId) {
            abort(404);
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
            'barcode' => ['nullable', 'string', 'max:80'],
            'price' => ['required', 'numeric', 'min:0'],
            'cost_price' => ['nullable', 'numeric', 'min:0'],
            'stock' => ['required', 'integer', 'min:0'],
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

        $product->update([
            'name' => trim($validated['name']),
            'sku' => $sku !== '' ? $sku : $product->sku,
            'barcode' => $this->nullableTrim($validated['barcode'] ?? null),
            'price' => (float) $validated['price'],
            'cost_price' => (float) ($validated['cost_price'] ?? 0),
            'stock' => (int) $validated['stock'],
            'category_id' => $validated['category_id'] ?? null,
            'brand_id' => $validated['brand_id'] ?? null,
            'description' => $this->nullableTrim($validated['description'] ?? null),
            'status' => $validated['status'] ?? $product->status,
            'image' => $imagePath,
        ]);

        $product->load(['category:id,name', 'brand:id,name']);

        return response()->json([
            'message' => 'Produk berhasil diperbarui.',
            'product' => $this->formatProduct($product),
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
            'category_id' => $p->category_id,
            'category_name' => $p->category?->name ?? 'Tanpa Kategori',
            'brand_id' => $p->brand_id,
            'brand_name' => $p->brand?->name ?? 'Tanpa Brand',
            'status' => $p->status ?? 'active',
            'image_url' => $p->image_url
                ? (str_starts_with($p->image_url, 'http') ? $p->image_url : url($p->image_url))
                : null,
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
