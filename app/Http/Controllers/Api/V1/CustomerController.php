<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Customer;
use App\Models\CustomerReceivable;
use App\Models\CustomerReceivablePayment;
use App\Models\Shift;
use App\Models\StoreCustomer;
use App\Models\Transaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class CustomerController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $tenantId = tenant_id();
        $search = trim((string) $request->query('search', ''));

        // 1 query terindeks untuk total sisa kasbon per pelanggan (zero N+1)
        $receivablesByCustomer = CustomerReceivable::whereIn('status', ['unpaid', 'partial'])
            ->selectRaw('customer_id, COALESCE(SUM(remaining_amount), 0) as balance, COUNT(*) as open_count')
            ->groupBy('customer_id')
            ->get()
            ->keyBy('customer_id');

        $totalReceivables = round((float) $receivablesByCustomer->sum('balance'), 2);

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
            ->map(function (Customer $c) use ($receivablesByCustomer) {
                $rec = $receivablesByCustomer->get($c->id);

                return $this->formatCustomer(
                    $c,
                    receivableBalance: round((float) ($rec->balance ?? 0), 2),
                    openReceivablesCount: (int) ($rec->open_count ?? 0),
                );
            })
            ->values();

        return response()->json([
            'customers' => $customers,
            'total_receivables' => $totalReceivables,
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
                'paymentMethod:id,name',
                'details.product:id,name',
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
                    'product_name' => $d->product_name ?: ($d->product?->name ?? 'Produk'),
                    'variant_name' => $d->variant_name,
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

    public function receivables(Customer $customer): JsonResponse
    {
        $tenantId = tenant_id();
        $this->assertBelongsToTenant($customer, $tenantId);

        $receivables = CustomerReceivable::with([
            'payments' => fn ($q) => $q->with('user:id,name')->latest('paid_at')->limit(20),
        ])
            ->where('customer_id', $customer->id)
            ->orderByRaw("CASE WHEN status = 'paid' THEN 1 ELSE 0 END")
            ->latest()
            ->limit(50)
            ->get();

        $balance = round(
            (float) $receivables->whereIn('status', ['unpaid', 'partial'])->sum('remaining_amount'),
            2,
        );

        return response()->json([
            'receivable_balance' => $balance,
            'receivables' => $receivables->map(fn (CustomerReceivable $r) => $this->formatReceivable($r))->values(),
        ]);
    }

    public function storeReceivable(Request $request, Customer $customer): JsonResponse
    {
        $tenantId = tenant_id();
        $this->assertBelongsToTenant($customer, $tenantId);

        $validated = $request->validate([
            'amount' => ['required', 'numeric', 'min:100', 'max:999999999'],
            'due_date' => ['nullable', 'date'],
            'notes' => ['nullable', 'string', 'max:300'],
        ]);

        $amount = round((float) $validated['amount'], 2);
        $code = 'KSB-'.now()->format('Ymd').'-'.strtoupper(bin2hex(random_bytes(2)));

        $receivable = CustomerReceivable::create([
            'customer_id' => $customer->id,
            'user_id' => $request->user()->id,
            'invoice_code' => $code,
            'total_amount' => $amount,
            'paid_amount' => 0,
            'remaining_amount' => $amount,
            'status' => 'unpaid',
            'due_date' => $validated['due_date'] ?? null,
            'notes' => $this->nullableTrim($validated['notes'] ?? null),
        ]);

        $receivable->load('payments');

        return response()->json([
            'message' => 'Kasbon berhasil dicatat.',
            'receivable' => $this->formatReceivable($receivable),
        ], 201);
    }

    public function payReceivable(Request $request, CustomerReceivable $receivable): JsonResponse
    {
        abort_unless((int) $receivable->tenant_id === (int) tenant_id(), 403);

        $validated = $request->validate([
            'amount' => ['required', 'numeric', 'min:100', 'max:999999999'],
            'payment_method' => ['nullable', 'string', 'max:40'],
            'notes' => ['nullable', 'string', 'max:300'],
        ]);

        $userId = $request->user()->id;
        $updated = null;
        $errorMessage = null;

        DB::transaction(function () use ($receivable, $validated, $userId, &$updated, &$errorMessage) {
            $locked = CustomerReceivable::whereKey($receivable->id)->lockForUpdate()->first();
            if (! $locked || $locked->status === 'paid' || $locked->remaining_amount <= 0) {
                $errorMessage = 'Kasbon ini sudah lunas.';

                return;
            }

            $payAmount = round((float) $validated['amount'], 2);
            if ($payAmount > $locked->remaining_amount) {
                $errorMessage = 'Nominal pembayaran melebihi sisa kasbon (Rp '.number_format($locked->remaining_amount, 0, ',', '.').').';

                return;
            }

            $activeShift = Shift::where('user_id', $userId)->whereNull('end_time')->first();

            CustomerReceivablePayment::create([
                'receivable_id' => $locked->id,
                'user_id' => $userId,
                'shift_id' => $activeShift?->id,
                'amount' => $payAmount,
                'payment_method' => trim((string) ($validated['payment_method'] ?? 'Tunai')) ?: 'Tunai',
                'notes' => $this->nullableTrim($validated['notes'] ?? null),
                'paid_at' => now(),
            ]);

            $newPaid = round((float) $locked->paid_amount + $payAmount, 2);
            $newRemaining = max(0.0, round((float) $locked->total_amount - $newPaid, 2));

            $locked->update([
                'paid_amount' => $newPaid,
                'remaining_amount' => $newRemaining,
                'status' => $newRemaining <= 0 ? 'paid' : 'partial',
            ]);

            $updated = $locked->fresh(['payments.user:id,name']);
        });

        if ($errorMessage !== null || ! $updated) {
            return response()->json([
                'message' => $errorMessage ?? 'Gagal memproses pembayaran kasbon.',
            ], 422);
        }

        return response()->json([
            'message' => $updated->status === 'paid'
                ? 'Kasbon telah lunas!'
                : 'Cicilan kasbon berhasil dicatat.',
            'receivable' => $this->formatReceivable($updated),
        ]);
    }

    private function formatReceivable(CustomerReceivable $r): array
    {
        return [
            'id' => $r->id,
            'customer_id' => $r->customer_id,
            'transaction_id' => $r->transaction_id,
            'invoice_code' => $r->invoice_code,
            'total_amount' => (float) $r->total_amount,
            'paid_amount' => (float) $r->paid_amount,
            'remaining_amount' => (float) $r->remaining_amount,
            'status' => $r->status,
            'due_date' => $r->due_date?->toDateString(),
            'notes' => $r->notes,
            'created_at' => $r->created_at?->toIso8601String(),
            'payments' => $r->relationLoaded('payments')
                ? $r->payments->map(fn (CustomerReceivablePayment $p) => [
                    'id' => $p->id,
                    'amount' => (float) $p->amount,
                    'payment_method' => $p->payment_method,
                    'notes' => $p->notes,
                    'cashier_name' => $p->user?->name ?? '-',
                    'paid_at' => $p->paid_at?->toIso8601String(),
                ])->values()
                : [],
        ];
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

    private function formatCustomer(
        Customer $c,
        float $receivableBalance = 0.0,
        int $openReceivablesCount = 0,
    ): array {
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
            'receivable_balance' => $receivableBalance,
            'open_receivables_count' => $openReceivablesCount,
            'last_visit_at' => $pivot?->last_visit_at?->toIso8601String(),
        ];
    }

    private function nullableTrim(?string $value): ?string
    {
        $trimmed = trim((string) $value);

        return $trimmed !== '' ? $trimmed : null;
    }
}
