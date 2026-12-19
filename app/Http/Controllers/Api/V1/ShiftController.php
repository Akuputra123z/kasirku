<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\PaymentMethod;
use App\Models\Shift;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class ShiftController extends Controller
{
    public function current(Request $request): JsonResponse
    {
        $activeShift = Shift::with('user:id,name')
            ->withCount(['transactions' => fn ($q) => $q->where('status', 'completed')])
            ->withSum(['transactions as transactions_sum_total_amount' => fn ($q) => $q->where('status', 'completed')], 'total_amount')
            ->where('user_id', $request->user()->id)
            ->whereNull('end_time')
            ->first();

        $recentShifts = Shift::with('user:id,name')
            ->withCount(['transactions' => fn ($q) => $q->where('status', 'completed')])
            ->withSum(['transactions as transactions_sum_total_amount' => fn ($q) => $q->where('status', 'completed')], 'total_amount')
            ->latest()
            ->take(10)
            ->get()
            ->map(fn (Shift $s) => $this->formatShift($s));

        return response()->json([
            'active_shift' => $activeShift ? $this->formatShift($activeShift, $this->calculateExpectedCash($activeShift)) : null,
            'recent_shifts' => $recentShifts,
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

    protected function calculateExpectedCash(Shift $shift): float
    {
        $cashMethodIds = PaymentMethod::whereRaw('LOWER(type) = ?', ['cash'])->pluck('id');

        if ($cashMethodIds->isEmpty()) {
            return (float) $shift->starting_cash;
        }

        $cashTotal = Transaction::where('shift_id', $shift->id)
            ->where('status', 'completed')
            ->whereIn('payment_method_id', $cashMethodIds)
            ->sum('total_amount');

        return (float) $shift->starting_cash + (float) $cashTotal;
    }

    /**
     * @return array<string, mixed>
     */
    private function formatShift(Shift $shift, ?float $overrideExpectedCash = null): array
    {
        return [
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
            'is_open' => $shift->end_time === null,
        ];
    }
}
