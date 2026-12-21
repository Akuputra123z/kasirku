<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Voucher;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class PromoController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $search = trim((string) $request->query('search', ''));

        $promos = Voucher::when($search !== '', function ($q) use ($search) {
            $q->where(function ($sub) use ($search) {
                $sub->where('code', 'like', "%{$search}%")
                    ->orWhere('name', 'like', "%{$search}%");
            });
        })
            ->latest()
            ->limit(150)
            ->get()
            ->map(fn (Voucher $v) => $this->formatPromo($v))
            ->values();

        return response()->json([
            'promos' => $promos,
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $tenantId = tenant_id();
        if ($request->has('code')) {
            $request->merge(['code' => strtoupper(trim((string) $request->input('code')))]);
        }

        $validated = $request->validate([
            'code' => [
                'required',
                'string',
                'max:50',
                Rule::unique('vouchers', 'code')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at'),
            ],
            'name' => ['required', 'string', 'min:2', 'max:255'],
            'type' => ['required', Rule::in(['percentage', 'fixed'])],
            'value' => ['required', 'numeric', 'min:1'],
            'min_order_amount' => ['nullable', 'numeric', 'min:0'],
            'max_discount' => ['nullable', 'numeric', 'min:0'],
            'max_uses' => ['nullable', 'integer', 'min:0'],
            'valid_from' => ['nullable', 'date'],
            'valid_until' => ['nullable', 'date'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $voucher = Voucher::create([
            'tenant_id' => $tenantId,
            'code' => strtoupper(trim($validated['code'])),
            'name' => trim($validated['name']),
            'type' => $validated['type'],
            'value' => (float) $validated['value'],
            'min_order_amount' => (float) ($validated['min_order_amount'] ?? 0),
            'max_discount' => isset($validated['max_discount']) && $validated['max_discount'] !== '' ? (float) $validated['max_discount'] : null,
            'max_uses' => isset($validated['max_uses']) && $validated['max_uses'] !== '' ? (int) $validated['max_uses'] : 0,
            'valid_from' => $validated['valid_from'] ?? now(),
            'valid_until' => $validated['valid_until'] ?? now()->addYear(),
            'is_active' => $validated['is_active'] ?? true,
        ]);

        return response()->json([
            'message' => 'Promo berhasil ditambahkan.',
            'promo' => $this->formatPromo($voucher),
        ], 201);
    }

    public function update(Request $request, Voucher $voucher): JsonResponse
    {
        $tenantId = tenant_id();
        if ((int) $voucher->tenant_id !== (int) $tenantId) {
            abort(404);
        }

        if ($request->has('code')) {
            $request->merge(['code' => strtoupper(trim((string) $request->input('code')))]);
        }

        $validated = $request->validate([
            'code' => [
                'sometimes',
                'required',
                'string',
                'max:50',
                Rule::unique('vouchers', 'code')
                    ->where('tenant_id', $tenantId)
                    ->whereNull('deleted_at')
                    ->ignore($voucher->id),
            ],
            'name' => ['sometimes', 'required', 'string', 'min:2', 'max:255'],
            'type' => ['sometimes', 'required', Rule::in(['percentage', 'fixed'])],
            'value' => ['sometimes', 'required', 'numeric', 'min:1'],
            'min_order_amount' => ['sometimes', 'nullable', 'numeric', 'min:0'],
            'max_discount' => ['sometimes', 'nullable', 'numeric', 'min:0'],
            'max_uses' => ['sometimes', 'nullable', 'integer', 'min:0'],
            'valid_from' => ['sometimes', 'nullable', 'date'],
            'valid_until' => ['sometimes', 'nullable', 'date'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $voucher->update([
            'code' => array_key_exists('code', $validated) ? strtoupper(trim($validated['code'])) : $voucher->code,
            'name' => array_key_exists('name', $validated) ? trim($validated['name']) : $voucher->name,
            'type' => $validated['type'] ?? $voucher->type,
            'value' => array_key_exists('value', $validated) ? (float) $validated['value'] : $voucher->value,
            'min_order_amount' => array_key_exists('min_order_amount', $validated) ? (float) ($validated['min_order_amount'] ?? 0) : $voucher->min_order_amount,
            'max_discount' => array_key_exists('max_discount', $validated) ? ($validated['max_discount'] !== null ? (float) $validated['max_discount'] : null) : $voucher->max_discount,
            'max_uses' => array_key_exists('max_uses', $validated) ? (int) ($validated['max_uses'] ?? 0) : $voucher->max_uses,
            'valid_from' => ! empty($validated['valid_from']) ? $validated['valid_from'] : $voucher->valid_from,
            'valid_until' => ! empty($validated['valid_until']) ? $validated['valid_until'] : $voucher->valid_until,
            'is_active' => array_key_exists('is_active', $validated) ? (bool) $validated['is_active'] : $voucher->is_active,
        ]);

        return response()->json([
            'message' => 'Promo berhasil diperbarui.',
            'promo' => $this->formatPromo($voucher->fresh()),
        ]);
    }

    public function destroy(Voucher $voucher): JsonResponse
    {
        if ((int) $voucher->tenant_id !== (int) tenant_id()) {
            abort(404);
        }

        $voucher->delete();

        return response()->json([
            'message' => 'Promo berhasil dihapus.',
        ]);
    }

    private function formatPromo(Voucher $v): array
    {
        return [
            'id' => $v->id,
            'code' => $v->code,
            'name' => $v->name,
            'type' => $v->type,
            'value' => (float) $v->value,
            'min_order_amount' => (float) ($v->min_order_amount ?? 0),
            'max_discount' => $v->max_discount !== null ? (float) $v->max_discount : null,
            'max_uses' => ($v->max_uses !== null && (int) $v->max_uses > 0) ? (int) $v->max_uses : null,
            'used_count' => (int) ($v->used_count ?? 0),
            'valid_from' => $v->valid_from?->toIso8601String(),
            'valid_until' => $v->valid_until?->toIso8601String(),
            'is_active' => (bool) $v->is_active,
        ];
    }
}
