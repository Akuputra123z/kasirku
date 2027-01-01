<?php

namespace App\Services;

use App\Models\TenantUser;
use App\Models\User;
use Illuminate\Support\Facades\Schema;

final class HppService
{
    private static ?bool $hasDetailCostCol = null;
    private static ?bool $hasMovementUnitCostCol = null;

    public static function hasTransactionDetailCostColumn(): bool
    {
        return self::$hasDetailCostCol ??= Schema::hasColumn('transaction_details', 'cost_price');
    }

    public static function hasStockMovementUnitCostColumn(): bool
    {
        return self::$hasMovementUnitCostCol ??= Schema::hasColumn('stock_movements', 'unit_cost');
    }
    /**
     * Menghitung HPP baru menggunakan metode Moving Weighted Average Cost:
     * HPP Baru = ((Stok Lama × HPP Lama) + (Stok Masuk × Harga Beli Baru)) / (Stok Lama + Stok Masuk).
     *
     * Jika stok lama <= 0 atau HPP lama <= 0, langsung memakai harga beli baru.
     */
    public static function calculateMovingAverage(
        int $currentStock,
        float $currentCost,
        int $incomingQty,
        float $incomingUnitCost,
    ): float {
        if ($incomingQty <= 0 || $incomingUnitCost <= 0) {
            return round(max(0.0, $currentCost), 2);
        }

        if ($currentStock <= 0 || $currentCost <= 0) {
            return round($incomingUnitCost, 2);
        }

        $totalUnits = $currentStock + $incomingQty;
        $weighted = (($currentStock * $currentCost) + ($incomingQty * $incomingUnitCost)) / $totalUnits;

        return round($weighted, 2);
    }

    /**
     * Hanya Owner dan Admin toko yang berhak melihat/mengubah HPP (Harga Modal)
     * dan rincian Laba Kotor/Bersih agar margin toko tidak bocor ke kasir/staff.
     */
    public static function canViewHpp(?User $user, ?int $tenantId = null): bool
    {
        if (! $user) {
            return false;
        }

        $resolvedTenantId = $tenantId ?? tenant_id();
        if (! $resolvedTenantId) {
            return false;
        }

        return TenantUser::where('user_id', $user->id)
            ->where('tenant_id', $resolvedTenantId)
            ->whereIn('role', ['owner', 'admin'])
            ->exists();
    }
}
