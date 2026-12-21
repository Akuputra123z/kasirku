<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Customer;
use App\Models\StoreCustomer;
use App\Models\Transaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CustomerController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $tenantId = tenant_id();
        $search = trim((string) $request->query('search', ''));

        $customers = Customer::whereHas('stores', fn ($q) => $q->where('tenant_id', $tenantId))
            ->with(['storeCustomer' => fn ($q) => $q->where('tenant_id', $tenantId)])
            ->withCount(['transactions' => fn ($q) => $q->where('tenant_id', $tenantId)])
            ->withSum(['transactions as tenant_total_spent' => fn ($q) => $q->where('tenant_id', $tenantId)], 'total_amount')
            ->when($search !== '', function ($q) use ($search) {
                $q->where(function ($sub) use ($search) {
                    $sub->where('name', 'like', "%{$search}%")
                        ->orWhere('phone', 'like', "%{$search}%")
                        ->orWhere('email', 'like', "%{$search}%");
                });
            })
            ->latest()
            ->limit(150)
            ->get()
            ->map(fn (Customer $c) => $this->formatCustomer($c))
            ->values();

        return response()->json([
            'customers' => $customers,
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $tenantId = tenant_id();

        $validated = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:160'],
            'phone' => ['nullable', 'string', 'max:30'],
            'email' => ['nullable', 'email', 'max:255'],
            'address' => ['nullable', 'string', 'max:500'],
        ]);

        $customer = Customer::create([
            'name' => trim($validated['name']),
            'phone' => $this->nullableTrim($validated['phone'] ?? null),
            'email' => $this->nullableTrim($validated['email'] ?? null),
            'address' => $this->nullableTrim($validated['address'] ?? null),
        ]);

        StoreCustomer::create([
            'customer_id' => $customer->id,
            'tenant_id' => $tenantId,
            'loyalty_points' => 0,
        ]);

        $customer->load(['storeCustomer' => fn ($q) => $q->where('tenant_id', $tenantId)]);
        $customer->transactions_count = 0;
        $customer->tenant_total_spent = 0;

        return response()->json([
            'message' => 'Pelanggan berhasil ditambahkan.',
            'customer' => $this->formatCustomer($customer),
        ], 201);
    }

    public function update(Request $request, Customer $customer): JsonResponse
    {
        $tenantId = tenant_id();
        $this->assertBelongsToTenant($customer, $tenantId);

        $validated = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:160'],
            'phone' => ['nullable', 'string', 'max:30'],
            'email' => ['nullable', 'email', 'max:255'],
            'address' => ['nullable', 'string', 'max:500'],
        ]);

        $customer->update([
            'name' => trim($validated['name']),
            'phone' => $this->nullableTrim($validated['phone'] ?? null),
            'email' => $this->nullableTrim($validated['email'] ?? null),
            'address' => $this->nullableTrim($validated['address'] ?? null),
        ]);

        $customer->load(['storeCustomer' => fn ($q) => $q->where('tenant_id', $tenantId)]);
        $customer->loadCount(['transactions' => fn ($q) => $q->where('tenant_id', $tenantId)]);
        $customer->loadSum(['transactions as tenant_total_spent' => fn ($q) => $q->where('tenant_id', $tenantId)], 'total_amount');

        return response()->json([
            'message' => 'Data pelanggan berhasil diperbarui.',
            'customer' => $this->formatCustomer($customer),
        ]);
    }

    public function destroy(Customer $customer): JsonResponse
    {
        $tenantId = tenant_id();
        $this->assertBelongsToTenant($customer, $tenantId);

        StoreCustomer::where('customer_id', $customer->id)
            ->where('tenant_id', $tenantId)
            ->delete();

        return response()->json([
            'message' => 'Pelanggan berhasil dihapus dari toko.',
        ]);
    }

    public function transactions(Request $request): JsonResponse
    {
        $tenantId = tenant_id();
        $customerId = $request->query('customer_id');
        $search = trim((string) $request->query('search', ''));

        $transactions = Transaction::where('tenant_id', $tenantId)
            ->whereNotNull('customer_id')
            ->with([
                'customer:id,name,phone',
                'user:id,name',
                'paymentMethod:id,name,code',
                'details.product:id,name',
                'details.variant:id,name',
            ])
            ->when($customerId !== null && $customerId !== '', fn ($q) => $q->where('customer_id', (int) $customerId))
            ->when($search !== '', function ($q) use ($search) {
                $q->where(function ($sub) use ($search) {
                    $sub->where('transaction_code', 'like', "%{$search}%")
                        ->orWhereHas('customer', fn ($c) => $c->where('name', 'like', "%{$search}%")->orWhere('phone', 'like', "%{$search}%"));
                });
            })
            ->latest()
            ->limit(100)
            ->get()
            ->map(fn (Transaction $t) => [
                'id' => $t->id,
                'transaction_code' => $t->transaction_code,
                'customer_id' => $t->customer_id,
                'customer_name' => $t->customer?->name,
                'customer_phone' => $t->customer?->phone,
                'cashier_name' => $t->user?->name ?? '-',
                'payment_method_name' => $t->paymentMethod?->name ?? 'Tunai',
                'subtotal_amount' => (float) $t->subtotal_amount,
                'discount_amount' => (float) $t->discount_amount,
                'tax_amount' => (float) $t->tax_amount,
                'total_amount' => (float) $t->total_amount,
                'paid_amount' => (float) $t->paid_amount,
                'change_amount' => (float) $t->change_amount,
                'status' => $t->status ?? 'completed',
                'created_at' => $t->created_at?->toIso8601String(),
                'items' => $t->details->map(fn ($d) => [
                    'product_name' => $d->product?->name ?? 'Produk',
                    'variant_name' => $d->variant?->name,
                    'quantity' => (int) $d->quantity,
                    'price' => (float) $d->price,
                    'subtotal' => (float) $d->subtotal,
                ])->values(),
            ])
            ->values();

        return response()->json([
            'transactions' => $transactions,
        ]);
    }

    private function assertBelongsToTenant(Customer $customer, int $tenantId): void
    {
        $exists = StoreCustomer::where('customer_id', $customer->id)
            ->where('tenant_id', $tenantId)
            ->exists();

        if (! $exists) {
            abort(404);
        }
    }

    private function formatCustomer(Customer $c): array
    {
        $pivot = $c->storeCustomer->first();
        $spent = (float) ($c->tenant_total_spent ?? $pivot?->total_spent ?? 0);

        return [
            'id' => $c->id,
            'name' => $c->name,
            'phone' => $c->phone ?? '',
            'email' => $c->email ?? '',
            'address' => $c->address ?? '',
            'loyalty_points' => (int) ($pivot?->loyalty_points ?? 0),
            'total_spent' => $spent,
            'transactions_count' => (int) ($c->transactions_count ?? 0),
            'last_visit_at' => $pivot?->last_visit_at?->toIso8601String(),
        ];
    }

    private function nullableTrim(?string $value): ?string
    {
        $trimmed = trim((string) $value);

        return $trimmed !== '' ? $trimmed : null;
    }
}
