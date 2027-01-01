<?php

namespace App\Console\Commands;

use App\Services\PpobReconciliationService;
use Illuminate\Console\Command;

class ReconcilePendingPpobOrders extends Command
{
    protected $signature = 'ppob:reconcile-pending
        {--min-age=2 : Umur minimum transaksi pending dalam menit sebelum dicek ulang}
        {--max-age=24 : Batas umur maksimum transaksi pending dalam jam}
        {--limit=40 : Maksimal transaksi yang dicek dalam satu eksekusi}';

    protected $description = 'Rekonsiliasi otomatis transaksi PPOB yang masih Pending ke Digiflazz dan auto-refund jika Gagal';

    public function handle(PpobReconciliationService $reconciliation): int
    {
        $minAge = max(0, (int) $this->option('min-age'));
        $maxAge = max(1, (int) $this->option('max-age'));
        $limit = max(1, min((int) $this->option('limit'), 100));

        $metrics = $reconciliation->reconcilePendingOrders(
            minAgeMinutes: $minAge,
            maxAgeHours: $maxAge,
            limit: $limit,
        );

        $this->info(sprintf(
            'PPOB reconcile selesai: checked=%d, completed=%d, failed_refunded=%d, still_pending=%d, errors=%d',
            $metrics['checked'],
            $metrics['completed'],
            $metrics['failed_refunded'],
            $metrics['still_pending'],
            $metrics['errors'],
        ));

        return self::SUCCESS;
    }
}
