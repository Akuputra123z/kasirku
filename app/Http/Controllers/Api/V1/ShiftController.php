<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\CashExpense;
use App\Models\PaymentMethod;
use App\Models\Shift;
use App\Models\TenantUser;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class ShiftController extends Controller
{
    public function current(Request $request): JsonResponse
    {
        $activeShift = Shift::with([
            'user:id,name',
            'expenses' => fn ($q) => $q->with('user:id,name')->latest('expense_date')->limit(30),
        ])
            ->withCount(['transactions' => fn ($q) => $q->where('status', 'completed')])
            ->withSum(['transactions as transactions_sum_total_amount' => fn ($q) => $q->where('status', 'completed')], 'total_amount')
            ->withSum('expenses as expenses_sum_amount', 'amount')
            ->where('user_id', $request->user()->id)
            ->whereNull('end_time')
            ->first();

        $recentShifts = Shift::with('user:id,name')
            ->withCount(['transactions' => fn ($q) => $q->where('status', 'completed')])
            ->withSum(['transactions as transactions_sum_total_amount' => fn ($q) => $q->where('status', 'completed')], 'total_amount')
            ->withSum('expenses as expenses_sum_amount', 'amount')
            ->latest()
            ->take(10)
            ->get()
            ->map(fn (Shift $s) => $this->formatShift($s));

        return response()->json([
            'active_shift' => $activeShift ? $this->formatShift($activeShift, $this->calculateExpectedCash($activeShift), includeExpenses: true) : null,
            'recent_shifts' => $recentShifts,
            'expense_categories' => CashExpense::CATEGORIES,
        ]);
    }

    public function start(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'starting_cash' => ['required', 'numeric', 'min:0', 'max:999999999'],
        ]);

        $shift = null;
        $userId = $request->user()->id;

        DB::transaction(function () use ($validated, $userId, &$shift) {
            User::whereKey($userId)->lockForUpdate()->first();

            if (Shift::where('user_id', $userId)->whereNull('end_time')->exists()) {
                return;
            }

            $shift = Shift::create([
                'user_id' => $userId,
                'start_time' => now(),
                'starting_cash' => (float) $validated['starting_cash'],
            ]);
        });

        if (! $shift) {
            return response()->json([
                'message' => 'Anda masih memiliki shift yang belum ditutup.',
            ], 422);
        }

        $shift->load('user:id,name');

        return response()->json([
            'message' => 'Shift berhasil dimulai.',
            'shift' => $this->formatShift($shift, (float) $shift->starting_cash),
        ], 201);
    }

    public function close(Request $request, Shift $shift): JsonResponse
    {
        $validated = $request->validate([
            'actual_cash' => ['required', 'numeric', 'min:0', 'max:999999999'],
            'notes' => ['nullable', 'string', 'max:500'],
        ]);

        $closedShift = null;
        $userId = $request->user()->id;

        DB::transaction(function () use ($shift, $validated, $userId, &$closedShift) {
            $lockedShift = Shift::whereKey($shift->id)->lockForUpdate()->first();

            if (! $lockedShift || $lockedShift->user_id !== $userId || $lockedShift->end_time !== null) {
                return;
            }

            $lockedShift->update([
                'end_time' => now(),
                'expected_cash' => $this->calculateExpectedCash($lockedShift),
                'actual_cash' => (float) $validated['actual_cash'],
                'notes' => $validated['notes'] ?? null,
            ]);

            $closedShift = $lockedShift->fresh('user:id,name');
        });

        if (! $closedShift) {
            return response()->json([
                'message' => 'Tindakan tidak valid atau shift sudah ditutup sebelumnya.',
            ], 422);
        }

        return response()->json([
            'message' => 'Shift berhasil ditutup.',
            'shift' => $this->formatShift($closedShift),
        ]);
    }

    public function storeExpense(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'category' => ['required', 'string', Rule::in(CashExpense::CATEGORIES)],
            'amount' => ['required', 'numeric', 'min:100', 'max:999999999'],
            'notes' => ['required', 'string', 'min:2', 'max:300'],
            'attach_to_active_shift' => ['nullable', 'boolean'],
        ]);

        $attachToShift = $validated['attach_to_active_shift'] ?? true;
        $shift = null;
        if ($attachToShift) {
            $shift = Shift::where('user_id', $request->user()->id)
                ->whereNull('end_time')
                ->first();
        }

        $expense = CashExpense::create([
            'shift_id' => $shift?->id,
            'user_id' => $request->user()->id,
            'category' => $validated['category'],
            'amount' => round((float) $validated['amount'], 2),
            'notes' => trim($validated['notes']),
            'expense_date' => now(),
        ]);

        $expense->load('user:id,name');

        return response()->json([
            'message' => 'Pengeluaran berhasil dicatat.',
            'expense' => $this->formatExpense($expense),
            'expected_cash' => $shift ? $this->calculateExpectedCash($shift) : null,
        ], 201);
    }

    public function destroyExpense(Request $request, CashExpense $expense): JsonResponse
    {
        abort_unless((int) $expense->tenant_id === (int) tenant_id(), 403);

        $isManager = TenantUser::where('user_id', $request->user()->id)
            ->where('tenant_id', tenant_id())
            ->whereIn('role', ['owner', 'admin'])
            ->exists();

        $isOwnOpenShift = $expense->user_id === $request->user()->id
            && $expense->shift_id !== null
            && Shift::whereKey($expense->shift_id)->whereNull('end_time')->exists();

        if (! $isManager && ! $isOwnOpenShift) {
            return response()->json([
                'message' => 'Hanya pemilik toko atau kasir pada shift aktif yang dapat menghapus pengeluaran ini.',
            ], 403);
        }

        $shiftId = $expense->shift_id;
        $expense->delete();

        $shift = $shiftId ? Shift::find($shiftId) : null;

        return response()->json([
            'message' => 'Catatan pengeluaran dihapus.',
            'expected_cash' => $shift ? $this->calculateExpectedCash($shift) : null,
        ]);
    }

    protected function calculateExpectedCash(Shift $shift): float
    {
        $cashMethodIds = PaymentMethod::whereRaw('LOWER(type) = ?', ['cash'])->pluck('id');

        $cashTotal = $cashMethodIds->isEmpty()
            ? 0.0
            : (float) Transaction::where('shift_id', $shift->id)
                ->where('status', 'completed')
                ->whereIn('payment_method_id', $cashMethodIds)
                ->sum('total_amount');

        $expensesTotal = (float) CashExpense::where('shift_id', $shift->id)->sum('amount');

        return round((float) $shift->starting_cash + $cashTotal - $expensesTotal, 2);
    }

    /**
     * @return array<string, mixed>
     */
    private function formatShift(Shift $shift, ?float $overrideExpectedCash = null, bool $includeExpenses = false): array
    {
        $data = [
            'id' => $shift->id,
            'cashier_name' => $shift->user?->name ?? '-',
            'start_time' => $shift->start_time?->toIso8601String(),
            'end_time' => $shift->end_time?->toIso8601String(),
            'starting_cash' => (float) $shift->starting_cash,
            'expected_cash' => $overrideExpectedCash ?? ($shift->expected_cash !== null ? (float) $shift->expected_cash : null),
            'actual_cash' => $shift->actual_cash !== null ? (float) $shift->actual_cash : null,
            'notes' => $shift->notes,
            'transactions_count' => (int) ($shift->transactions_count ?? 0),
            'transactions_total' => (float) ($shift->transactions_sum_total_amount ?? 0),
            'expenses_total' => (float) ($shift->expenses_sum_amount ?? 0),
            'is_open' => $shift->end_time === null,
        ];

        if ($includeExpenses && $shift->relationLoaded('expenses')) {
            $data['expenses'] = $shift->expenses->map(fn (CashExpense $e) => $this->formatExpense($e))->values();
        }

        return $data;
    }

    /**
     * @return array<string, mixed>
     */
    private function formatExpense(CashExpense $expense): array
    {
        return [
            'id' => $expense->id,
            'shift_id' => $expense->shift_id,
            'category' => $expense->category,
            'amount' => (float) $expense->amount,
            'notes' => $expense->notes,
            'cashier_name' => $expense->user?->name ?? '-',
            'expense_date' => $expense->expense_date?->toIso8601String(),
        ];
    }
}
