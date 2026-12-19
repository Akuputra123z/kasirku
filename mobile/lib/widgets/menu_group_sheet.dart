import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../screens/catalog_screen.dart';
import '../screens/report_screen.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';

/// Menampilkan Menu Cepat Bottom Sheet dengan pilihan penting saja.
Future<void> showMenuGroupSheet(
  BuildContext context, {
  required VoidCallback onOpenShift,
  required VoidCallback onOpenSettings,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => _MenuGroupSheetContent(
      parentContext: context,
      onOpenShift: onOpenShift,
      onOpenSettings: onOpenSettings,
    ),
  );
}

class _MenuGroupSheetContent extends StatelessWidget {
  final BuildContext parentContext;
  final VoidCallback onOpenShift;
  final VoidCallback onOpenSettings;

  const _MenuGroupSheetContent({
    required this.parentContext,
    required this.onOpenShift,
    required this.onOpenSettings,
  });

  void _closeAndRun(BuildContext sheetCtx, VoidCallback action) {
    Navigator.of(sheetCtx).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) => action());
  }

  void _openCatalog(BuildContext sheetCtx) {
    _closeAndRun(sheetCtx, () {
      if (!parentContext.mounted) return;
      Navigator.of(parentContext).push(
        MaterialPageRoute<void>(
          builder: (_) => const CatalogScreen(),
        ),
      );
    });
  }

  void _openReport(BuildContext sheetCtx) {
    _closeAndRun(sheetCtx, () {
      if (!parentContext.mounted) return;
      Navigator.of(parentContext).push(
        MaterialPageRoute<void>(
          builder: (_) => const ReportScreen(
            initialPeriod: 'today',
            initialTab: 0,
          ),
        ),
      );
    });
  }

  Future<void> _handleLogout(BuildContext sheetCtx) async {
    Navigator.of(sheetCtx).pop();
    if (!parentContext.mounted) return;

    final confirm = await showDialog<bool>(
      context: parentContext,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Keluar dari Akun?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
          ),
        ),
        content: const Text(
          'Pastikan shift kasir sudah ditutup sebelum keluar dari perangkat ini.',
          style: TextStyle(fontSize: 13.5, color: AppColors.slate600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirm == true && parentContext.mounted) {
      await parentContext.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final pos = context.watch<PosProvider>();

    final store = pos.store ?? auth.store;
    final user = auth.user;
    final hasActiveShift = pos.activeShift != null;
    final lowStockCount = pos.products.where((p) => p.stock <= 5).length;

    final items = <_MenuTileData>[
      _MenuTileData(
        icon: Icons.schedule_rounded,
        label: 'Shift Kasir',
        iconColor: hasActiveShift ? AppColors.green : AppColors.orange,
        bgColor: hasActiveShift ? AppColors.greenSoft : AppColors.orangeSoft,
        dotColor: hasActiveShift ? AppColors.green : AppColors.orange,
        onTap: () => _closeAndRun(context, onOpenShift),
      ),
      _MenuTileData(
        icon: Icons.bar_chart_rounded,
        label: 'Laporan',
        iconColor: AppColors.orange,
        bgColor: AppColors.orangeSoft,
        onTap: () => _openReport(context),
      ),
      _MenuTileData(
        icon: Icons.inventory_2_rounded,
        label: 'Kelola Produk',
        iconColor: const Color(0xFF0E4A3A),
        bgColor: AppColors.greenSoft,
        onTap: () => _openCatalog(context),
      ),
      _MenuTileData(
        icon: Icons.warning_amber_rounded,
        label: 'Stok Menipis',
        iconColor: lowStockCount > 0 ? AppColors.danger : AppColors.slate700,
        bgColor:
            lowStockCount > 0 ? const Color(0xFFFEF2F2) : AppColors.slate100,
        badgeText: lowStockCount > 0 ? '$lowStockCount' : null,
        badgeColor: AppColors.danger,
        onTap: () => _closeAndRun(
          context,
          () => _showLowStockSheet(parentContext),
        ),
      ),
      _MenuTileData(
        icon: Icons.tune_rounded,
        label: 'Pengaturan',
        iconColor: AppColors.navy,
        bgColor: AppColors.slate100,
        onTap: () => _closeAndRun(context, onOpenSettings),
      ),
      _MenuTileData(
        icon: Icons.logout_rounded,
        label: 'Keluar',
        iconColor: AppColors.danger,
        bgColor: const Color(0xFFFEF2F2),
        onTap: () => _handleLogout(context),
      ),
    ];

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.slate300,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              // Compact Store & Shift Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 12),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.orangeSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.orangeBorder),
                      ),
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: AppColors.orange,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            store?.name ?? AppColors.brandName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user != null
                                ? '${user.name} • ${user.storeRole.toUpperCase()}'
                                : 'Menu Utama',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.slate500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _closeAndRun(context, onOpenShift),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: hasActiveShift
                              ? AppColors.greenSoft
                              : AppColors.orangeSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: hasActiveShift
                                ? AppColors.green.withValues(alpha: 0.25)
                                : AppColors.orangeBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: hasActiveShift
                                    ? AppColors.green
                                    : AppColors.orange,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              hasActiveShift ? 'Shift Aktif' : 'Buka Shift',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: hasActiveShift
                                    ? AppColors.green
                                    : AppColors.orange,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              // Compact 3-column grid of essential actions
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 14,
                    mainAxisExtent: 88,
                  ),
                  itemBuilder: (_, idx) => _MenuGroupTile(data: items[idx]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuTileData {
  final IconData icon;
  final String label;
  final Color iconColor;
  final Color bgColor;
  final Color? dotColor;
  final String? badgeText;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _MenuTileData({
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.bgColor,
    this.dotColor,
    this.badgeText,
    this.badgeColor,
    required this.onTap,
  });
}

class _MenuGroupTile extends StatelessWidget {
  final _MenuTileData data;

  const _MenuGroupTile({required this.data});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: data.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: data.bgColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.border.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Icon(data.icon, size: 23, color: data.iconColor),
                  ),
                  if (data.badgeText != null)
                    Positioned(
                      top: -4,
                      right: -6,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 18),
                        height: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: data.badgeColor ?? AppColors.orange,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          data.badgeText!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  else if (data.dotColor != null)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: data.dotColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.8),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                data.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sheet Daftar Produk Stok Menipis (instan dari state PosProvider + sinkronisasi)
Future<void> _showLowStockSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final pos = sheetCtx.watch<PosProvider>();
      final lowStock = pos.products.where((p) => p.stock <= 5).toList()
        ..sort((a, b) => a.stock.compareTo(b.stock));

      return Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.72,
          ),
          child: Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.slate300,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Stok Menipis (${lowStock.length})',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => pos.loadBootstrap(),
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('Segarkan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (lowStock.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Column(
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 40,
                            color: AppColors.green,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Semua stok produk masih aman (> 5).',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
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
                        itemCount: lowStock.length,
                        separatorBuilder: (ctx, i) =>
                            const Divider(height: 1, color: AppColors.border),
                        itemBuilder: (_, idx) {
                          final ProductItem item = lowStock[idx];
                          final isOut = item.stock <= 0;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.navy,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${item.sku ?? item.categoryName} • ${formatRupiah(item.price)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.slate500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isOut
                                        ? const Color(0xFFFEF2F2)
                                        : AppColors.orangeSoft,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: isOut
                                          ? AppColors.danger
                                              .withValues(alpha: 0.3)
                                          : AppColors.orangeBorder,
                                    ),
                                  ),
                                  child: Text(
                                    isOut ? 'Habis' : 'Sisa ${item.stock}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: isOut
                                          ? AppColors.danger
                                          : AppColors.orange,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
