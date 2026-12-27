import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/pos_provider.dart';
import '../services/offline_queue_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../utils/form_feedback.dart';

/// Banner ringkas status Mode Offline & antrean transaksi lokal.
/// Tidak menampilkan apa pun (`SizedBox.shrink`) ketika online & antrean kosong.
class OfflineQueueBanner extends StatelessWidget {
  const OfflineQueueBanner({
    super.key,
    this.margin = const EdgeInsets.fromLTRB(16, 8, 16, 2),
  });

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final pendingCount =
        context.select<PosProvider, int>((p) => p.pendingOfflineCount);
    final syncing =
        context.select<PosProvider, bool>((p) => p.syncingOfflineQueue);
    final isOffline = context.select<PosProvider, bool>((p) => p.isOffline);

    if (pendingCount == 0 && !isOffline) {
      return const SizedBox.shrink();
    }

    final hasQueue = pendingCount > 0;
    final bgColor = hasQueue
        ? AppColors.navy
        : AppColors.amber.withValues(alpha: 0.14);
    final fgColor = hasQueue ? Colors.white : AppColors.navy;

    return Padding(
      padding: margin,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: hasQueue ? () => showOfflineQueueSheet(context) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: hasQueue
                        ? AppColors.amber.withValues(alpha: 0.18)
                        : AppColors.amber.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: syncing
                      ? const Padding(
                          padding: EdgeInsets.all(7),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.amber,
                          ),
                        )
                      : Icon(
                          hasQueue
                              ? Icons.cloud_upload_outlined
                              : Icons.wifi_off_rounded,
                          size: 18,
                          color: hasQueue ? AppColors.amber : AppColors.navy,
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        hasQueue
                            ? (syncing
                                ? 'Menyinkronkan $pendingCount transaksi...'
                                : '$pendingCount transaksi menunggu sinkronisasi')
                            : 'Mode Offline Aktif',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: fgColor,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        hasQueue
                            ? 'Ketuk untuk lihat antrean atau sinkron sekarang'
                            : 'Transaksi tunai tetap tersimpan & auto-sync saat online',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: hasQueue
                              ? Colors.white.withValues(alpha: 0.72)
                              : AppColors.slate600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasQueue) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.amber,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Lihat',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet manajemen antrean transaksi offline (lihat detail, sinkronkan
/// manual, atau hapus transaksi yang gagal validasi permanen).
Future<void> showOfflineQueueSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _OfflineQueueSheetBody(),
  );
}

class _OfflineQueueSheetBody extends StatelessWidget {
  const _OfflineQueueSheetBody();

  Future<void> _syncNow(BuildContext context) async {
    final pos = context.read<PosProvider>();
    final res = await pos.syncOfflineQueue(silent: false);
    if (!context.mounted) return;

    if (res.syncedCount > 0 && res.failedCount == 0 && !res.stoppedByNetwork) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${res.syncedCount} transaksi offline berhasil disinkronkan ke server!',
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.green,
          ),
        );
      if (pos.pendingOfflineCount == 0 && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }

    if (res.stoppedByNetwork) {
      showFormValidationAlert(
        context,
        res.syncedCount > 0
            ? '${res.syncedCount} tersinkron, sisanya masih menunggu koneksi internet.'
            : 'Koneksi internet belum tersedia. Transaksi tetap aman tersimpan di HP.',
        'Masih Offline',
      );
      return;
    }

    if (res.failedCount > 0) {
      showFormValidationAlert(
        context,
        '${res.failedCount} transaksi gagal divalidasi server. Cek keterangan di bawah.',
        'Perlu Perhatian',
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    OfflineTransactionEntry entry,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus dari Antrean?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        content: Text(
          'Transaksi ${entry.clientRef} (${formatRupiah(entry.totalAmount)}) belum masuk ke server. Yakin ingin menghapusnya dari antrean lokal?',
          style: const TextStyle(fontSize: 13, color: AppColors.slate600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<PosProvider>().removeOfflineTransaction(
            entry.clientRef,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = context.select<PosProvider, List<OfflineTransactionEntry>>(
      (p) => p.pendingOfflineTransactions,
    );
    final syncing =
        context.select<PosProvider, bool>((p) => p.syncingOfflineQueue);
    final timeFmt = DateFormat('d MMM, HH:mm', 'id_ID');

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.navy.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.cloud_sync_rounded,
                    color: AppColors.navy,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Antrean Transaksi Offline',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      Text(
                        items.isEmpty
                            ? 'Semua transaksi sudah tersinkron'
                            : '${items.length} transaksi tersimpan aman di perangkat',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.slate500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.slate50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.cloud_done_rounded,
                      size: 36,
                      color: AppColors.green,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Tidak ada antrean offline',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final entry = items[index];
                    final hasErr = entry.hasValidationError;
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: hasErr
                              ? AppColors.danger.withValues(alpha: 0.4)
                              : AppColors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '#${entry.clientRef}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: hasErr
                                      ? const Color(0xFFFEE2E2)
                                      : AppColors.amber.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  hasErr ? 'Gagal Validasi' : 'Menunggu Sinyal',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: hasErr
                                        ? AppColors.danger
                                        : AppColors.navy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${entry.itemCount} item · ${entry.paymentMethodName} · ${timeFmt.format(entry.createdAt)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.slate500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                formatRupiah(entry.totalAmount),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navy,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          if (hasErr) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    size: 15,
                                    color: AppColors.danger,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      entry.lastError!,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF991B1B),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Hapus dari antrean',
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                      color: AppColors.danger,
                                    ),
                                    onPressed: () =>
                                        _confirmDelete(context, entry),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            if (items.isNotEmpty) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                  onPressed: syncing ? null : () => _syncNow(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: syncing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.sync_rounded, size: 19),
                  label: Text(
                    syncing ? 'Menyinkronkan...' : 'Sinkronkan Semua Sekarang',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
