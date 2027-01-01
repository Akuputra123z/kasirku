import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/business_category.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../services/local_cache.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../widgets/offline_queue_sheet.dart';
import 'catalog_screen.dart';
import 'customer_screen.dart';
import 'ppob_screen.dart';
import 'promo_screen.dart';
import 'report_screen.dart';
import 'staff_screen.dart';

class HomeMenuScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback onOpenPos;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenShift;
  final VoidCallback onOpenSettings;

  const HomeMenuScreen({
    super.key,
    required this.isActive,
    required this.onOpenPos,
    required this.onOpenHistory,
    required this.onOpenShift,
    required this.onOpenSettings,
  });

  @override
  State<HomeMenuScreen> createState() => _HomeMenuScreenState();
}

class _HomeMenuScreenState extends State<HomeMenuScreen> {
  bool _loading = true;
  double _todayRevenue = 0;
  int _todayTransactions = 0;
  double _totalReceivables = 0;
  int _openReceivablesCount = 0;
  int _receivableCustomersCount = 0;
  int? _apiTotalProducts;
  int? _apiLowStockCount;
  List<Map<String, dynamic>> _paymentBreakdown = [];
  int _lastSeenRevision = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDashboard();
    });
  }

  @override
  void didUpdateWidget(covariant HomeMenuScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadDashboard(silent: true);
    }
  }

  void _applyDashboardData(Map<String, dynamic> data) {
    _todayRevenue = (data['today_revenue'] as num?)?.toDouble() ?? 0;
    _todayTransactions = (data['today_transactions'] as num?)?.toInt() ?? 0;
    _totalReceivables = (data['total_receivables'] as num?)?.toDouble() ?? 0;
    _openReceivablesCount =
        (data['open_receivables_count'] as num?)?.toInt() ?? 0;
    _receivableCustomersCount =
        (data['receivable_customers_count'] as num?)?.toInt() ?? 0;
    _apiTotalProducts = (data['total_products'] as num?)?.toInt();
    _apiLowStockCount = (data['low_stock_count'] as num?)?.toInt();
    _paymentBreakdown = ((data['payment_breakdown'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  Future<void> _loadDashboard({bool silent = false}) async {
    var hydratedFromCache = false;
    if (!silent && _loading) {
      final cached = await LocalCache.readJson(LocalCache.dashboardKey);
      if (cached != null && mounted) {
        setState(() {
          _applyDashboardData(cached);
          _loading = false;
        });
        hydratedFromCache = true;
      }
    }

    if (!silent && !hydratedFromCache && mounted) {
      setState(() => _loading = true);
    }
    try {
      final api = context.read<AuthProvider>().api;
      final data = await api.get('/dashboard');
      if (!mounted) return;
      LocalCache.writeJson(LocalCache.dashboardKey, data);
      setState(() {
        _applyDashboardData(data);
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _loadDashboard(silent: true),
      context.read<PosProvider>().loadBootstrap(silent: true),
    ]);
  }

  void _openCatalog() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CatalogScreen()),
    );
  }

  void _openReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ReportScreen(initialPeriod: 'today', initialTab: 0),
      ),
    );
  }

  Future<void> _openCustomers({bool onlyKasbon = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerScreen(initialOnlyKasbon: onlyKasbon),
      ),
    );
    if (mounted) _loadDashboard(silent: true);
  }

  void _openPromos() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PromoScreen()),
    );
  }

  void _openStaff() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const StaffScreen()),
    );
  }

  void _openPpob() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PpobScreen()),
    );
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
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

    if (confirm == true && mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  void _showLowStockSheet(List<ProductItem> lowStockProducts) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
          ),
          child: Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.slate300,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Stok Menipis',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Produk aktif dengan sisa stok ≤ 5',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.slate500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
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
                Flexible(
                  child: lowStockProducts.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: 40,
                            horizontal: 24,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 40,
                                color: AppColors.green,
                              ),
                              SizedBox(height: 10),
                              Text(
                                'Semua stok produk dalam kondisi aman',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: lowStockProducts.length,
                          separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            indent: 20,
                            endIndent: 20,
                            color: AppColors.border,
                          ),
                          itemBuilder: (_, i) {
                            final p = lowStockProducts[i];
                            final isOut = p.stock <= 0;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 2,
                              ),
                              title: Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              subtitle: Text(
                                formatRupiah(p.price),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.slate500,
                                ),
                              ),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isOut
                                      ? const Color(0xFFFEF2F2)
                                      : AppColors.orangeSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  isOut ? 'Habis' : 'Sisa ${p.stock}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: isOut
                                        ? AppColors.danger
                                        : AppColors.amberDeep,
                                  ),
                                ),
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
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final pos = context.watch<PosProvider>();

    if (_lastSeenRevision != -1 && pos.transactionRevision != _lastSeenRevision) {
      _lastSeenRevision = pos.transactionRevision;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadDashboard(silent: true);
      });
    } else if (_lastSeenRevision == -1) {
      _lastSeenRevision = pos.transactionRevision;
    }

    final store = pos.store ?? auth.store;
    final user = auth.user;
    final hasActiveShift = pos.activeShift != null;
    final lowStockProducts =
        pos.products.where((p) => p.stock <= 5).toList()
          ..sort((a, b) => a.stock.compareTo(b.stock));
    final lowStockCount = _apiLowStockCount ?? lowStockProducts.length;
    final totalProducts = _apiTotalProducts ?? pos.products.length;
    final todayLabel = DateFormat('EEE, d MMM yyyy', 'id_ID').format(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            final compact = viewport.maxWidth < 360;
            final isTablet = viewport.maxWidth >= 640;
            final hPad = compact ? 14.0 : (isTablet ? 28.0 : 20.0);
            final heroPad = compact ? 16.0 : 20.0;

            return RefreshIndicator(
              color: AppColors.navy,
              onRefresh: _refreshAll,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    // ── Top Store Identity & Shift Pill ──────────────────────
                    Row(
                      children: [
                        _StoreMark(logoUrl: store?.logoUrl),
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
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user != null
                                    ? '${user.name} · ${user.storeRole.toUpperCase()}'
                                    : todayLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.slate500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: widget.onOpenShift,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: hasActiveShift
                                      ? AppColors.green.withValues(alpha: 0.3)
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
                                          : AppColors.amber,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    hasActiveShift ? 'Shift Aktif' : 'Buka Shift',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: hasActiveShift
                                          ? AppColors.green
                                          : AppColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // ── Hero Operational Summary Card ────────────────────────
                    const OfflineQueueBanner(
                      margin: EdgeInsets.only(bottom: 12),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF131A38),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: LayoutBuilder(
                          builder: (context, cardConstraints) {
                            final cardWidth = cardConstraints.maxWidth;
                            final isNarrowCard = cardWidth < 330;
                            final mascotWidth =
                                (cardWidth * (isNarrowCard ? 0.34 : 0.37))
                                    .clamp(98.0, 178.0);
                            final contentRightPad =
                                (mascotWidth - 4).clamp(94.0, 174.0);

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Zona Atas: Omzet & Badge Metode Bayar (kiri) + Maskot Capybara (kanan)
                                Stack(
                                  children: [
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      width: mascotWidth,
                                      child: IgnorePointer(
                                        child: Image.asset(
                                          'assets/images/capybara_home_omzet.jpeg',
                                          fit: BoxFit.contain,
                                          alignment: Alignment.bottomRight,
                                          gaplessPlayback: true,
                                          filterQuality: FilterQuality.medium,
                                          semanticLabel: 'Maskot Omzet MejaKas',
                                        ),
                                      ),
                                    ),
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minHeight:
                                            isNarrowCard ? 124.0 : 140.0,
                                      ),
                                      child: Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          heroPad,
                                          heroPad,
                                          contentRightPad,
                                          heroPad,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 2,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  'OMZET HARI INI',
                                                  style: TextStyle(
                                                    fontSize:
                                                        isNarrowCard ? 10 : 11,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.8,
                                                    color: Colors.white
                                                        .withValues(
                                                            alpha: 0.72),
                                                  ),
                                                ),
                                                Text(
                                                  '• $todayLabel',
                                                  style: TextStyle(
                                                    fontSize: isNarrowCard
                                                        ? 10
                                                        : 10.5,
                                                    fontWeight: FontWeight.w500,
                                                    color: Colors.white
                                                        .withValues(
                                                            alpha: 0.58),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            _loading
                                                ? Container(
                                                    height: 34,
                                                    width: 150,
                                                    decoration: BoxDecoration(
                                                      color: Colors.white12,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                    ),
                                                  )
                                                : FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Text(
                                                      formatRupiah(
                                                          _todayRevenue),
                                                      maxLines: 1,
                                                      style: TextStyle(
                                                        fontFamily:
                                                            'PlusJakartaSans',
                                                        fontSize: isNarrowCard
                                                            ? 24
                                                            : 28,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: Colors.white,
                                                        letterSpacing: -0.7,
                                                        fontFeatures: const [
                                                          FontFeature
                                                              .tabularFigures(),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                            const SizedBox(height: 10),
                                            Container(
                                              width: 36,
                                              height: 3.5,
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF4B942),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            ),
                                            if (_paymentBreakdown
                                                .isNotEmpty) ...[
                                              const SizedBox(height: 12),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: _paymentBreakdown
                                                    .take(3)
                                                    .map((item) {
                                                  final name =
                                                      (item['name'] ?? '')
                                                          .toString();
                                                  final total =
                                                      (item['total'] as num?)
                                                              ?.toDouble() ??
                                                          0;
                                                  return Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 4.5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.12),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              999),
                                                    ),
                                                    child: Text(
                                                      '$name • ${formatRupiah(total)}',
                                                      style: TextStyle(
                                                        fontSize: isNarrowCard
                                                            ? 10.5
                                                            : 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors.white
                                                            .withValues(
                                                                alpha: 0.92),
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                // Zona Bawah Full-Width: 3 Metrik Lega Tanpa Terpotong
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isNarrowCard ? 8 : 12,
                                    vertical: 13,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.05),
                                    border: Border(
                                      top: BorderSide(
                                        color: Colors.white
                                            .withValues(alpha: 0.12),
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _MetricCell(
                                          label: 'Transaksi',
                                          value: '$_todayTransactions',
                                        ),
                                      ),
                                      Container(
                                        width: 1,
                                        height: 28,
                                        color: Colors.white
                                            .withValues(alpha: 0.14),
                                      ),
                                      Expanded(
                                        child: _MetricCell(
                                          label: 'Produk Aktif',
                                          value: '$totalProducts',
                                        ),
                                      ),
                                      Container(
                                        width: 1,
                                        height: 28,
                                        color: Colors.white
                                            .withValues(alpha: 0.14),
                                      ),
                                      Expanded(
                                        child: InkWell(
                                          onTap: () => _showLowStockSheet(
                                            lowStockProducts,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: _MetricCell(
                                            label: 'Stok Menipis',
                                            value: '$lowStockCount',
                                            highlight: lowStockCount > 0
                                                ? const Color(0xFFF4B942)
                                                : null,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ── Primary Quick Action Strip ───────────────────────────
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.navy,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: widget.onOpenPos,
                            icon: const Icon(
                              Icons.point_of_sale_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Buka Kasir',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.ink,
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: BusinessCategories.byKey(
                                        store?.businessCategory)
                                    .prioritizePpob
                                ? _openPpob
                                : _openCatalog,
                            icon: Icon(
                              BusinessCategories.byKey(store?.businessCategory)
                                      .prioritizePpob
                                  ? Icons.bolt_rounded
                                  : Icons.add_box_outlined,
                              size: 18,
                            ),
                            label: Text(
                              BusinessCategories.byKey(store?.businessCategory)
                                      .prioritizePpob
                                  ? 'Pulsa & PPOB'
                                  : 'Kelola Produk',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // ── Piutang/Kasbon & Pulsa/PPOB (urutan adaptif sesuai Kategori Usaha) ──
                    if (isTablet)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: BusinessCategories.byKey(
                                    store?.businessCategory)
                                .prioritizePpob
                            ? [
                                Expanded(
                                  child: _PpobHighlightCard(onTap: _openPpob),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _ReceivablesSummaryCard(
                                    totalReceivables: _totalReceivables,
                                    customersCount: _receivableCustomersCount,
                                    openCount: _openReceivablesCount,
                                    onTap: () => _openCustomers(
                                      onlyKasbon: _totalReceivables > 0,
                                    ),
                                  ),
                                ),
                              ]
                            : [
                                Expanded(
                                  child: _ReceivablesSummaryCard(
                                    totalReceivables: _totalReceivables,
                                    customersCount: _receivableCustomersCount,
                                    openCount: _openReceivablesCount,
                                    onTap: () => _openCustomers(
                                      onlyKasbon: _totalReceivables > 0,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _PpobHighlightCard(onTap: _openPpob),
                                ),
                              ],
                      )
                    else if (BusinessCategories.byKey(store?.businessCategory)
                        .prioritizePpob) ...[
                      _PpobHighlightCard(onTap: _openPpob),
                      const SizedBox(height: 14),
                      _ReceivablesSummaryCard(
                        totalReceivables: _totalReceivables,
                        customersCount: _receivableCustomersCount,
                        openCount: _openReceivablesCount,
                        onTap: () => _openCustomers(
                          onlyKasbon: _totalReceivables > 0,
                        ),
                      ),
                    ] else ...[
                      _ReceivablesSummaryCard(
                        totalReceivables: _totalReceivables,
                        customersCount: _receivableCustomersCount,
                        openCount: _openReceivablesCount,
                        onTap: () => _openCustomers(
                          onlyKasbon: _totalReceivables > 0,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _PpobHighlightCard(onTap: _openPpob),
                    ],
                    const SizedBox(height: 22),

                    // ── Operasional Toko (Grid 3×3 Simetris, Urutan Adaptif Kategori) ──
                    const _SectionHeader('OPERASIONAL TOKO'),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 560;
                        final cols = isWide
                            ? 4
                            : (constraints.maxWidth < 280 ? 2 : 3);
                        final categoryMeta = BusinessCategories.byKey(
                          store?.businessCategory,
                        );
                        final adaptiveMap = <String, _QuickTileData>{
                          'katalog': _QuickTileData(
                            icon: Icons.inventory_2_outlined,
                            svgAsset: 'assets/images/home/katalog.svg',
                            label: 'Katalog',
                            meta: '$totalProducts item',
                            onTap: _openCatalog,
                          ),
                          'laporan': _QuickTileData(
                            icon: Icons.bar_chart_rounded,
                            svgAsset: 'assets/images/home/laporan.svg',
                            label: 'Laporan',
                            meta: 'Grafik',
                            onTap: _openReport,
                          ),
                          'shift': _QuickTileData(
                            icon: Icons.schedule_rounded,
                            svgAsset: 'assets/images/home/shift.svg',
                            label: 'Shift',
                            meta: hasActiveShift ? 'Aktif' : 'Tutup',
                            dotColor: hasActiveShift
                                ? AppColors.green
                                : AppColors.amber,
                            onTap: widget.onOpenShift,
                          ),
                          'pelanggan': _QuickTileData(
                            icon: Icons.people_outline_rounded,
                            svgAsset: 'assets/images/home/pelanggan.svg',
                            label: 'Pelanggan',
                            meta: 'Daftar & Trx',
                            onTap: _openCustomers,
                          ),
                          'promo': _QuickTileData(
                            icon: Icons.local_offer_outlined,
                            svgAsset: 'assets/images/home/promo.svg',
                            label: 'Promo',
                            meta: 'Voucher',
                            onTap: _openPromos,
                          ),
                          'karyawan': _QuickTileData(
                            icon: Icons.badge_outlined,
                            svgAsset: 'assets/images/home/karyawan.svg',
                            label: 'Karyawan',
                            meta: 'Staf & Akses',
                            onTap: _openStaff,
                          ),
                        };
                        final tiles = <_QuickTileData>[
                          for (final key in categoryMeta.tileOrder)
                            if (adaptiveMap.containsKey(key)) adaptiveMap[key]!,
                          _QuickTileData(
                            icon: Icons.warning_amber_rounded,
                            svgAsset: 'assets/images/home/stok.svg',
                            label: 'Stok',
                            meta: lowStockCount > 0
                                ? '$lowStockCount tipis'
                                : 'Aman',
                            badgeText:
                                lowStockCount > 0 ? '$lowStockCount' : null,
                            isAlert: lowStockCount > 0,
                            onTap: () => _showLowStockSheet(lowStockProducts),
                          ),
                          _QuickTileData(
                            icon: Icons.receipt_long_outlined,
                            svgAsset: 'assets/images/home/riwayat.svg',
                            label: 'Riwayat',
                            meta: '$_todayTransactions hari ini',
                            onTap: widget.onOpenHistory,
                          ),
                          _QuickTileData(
                            icon: Icons.tune_rounded,
                            svgAsset: 'assets/images/home/pengaturan.svg',
                            label: 'Pengaturan',
                            meta: 'Toko & Struk',
                            onTap: widget.onOpenSettings,
                          ),
                        ];

                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: tiles.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            mainAxisExtent: isWide ? 118 : 112,
                          ),
                          itemBuilder: (_, i) => _QuickTile(data: tiles[i]),
                        );
                      },
                    ),
                    const SizedBox(height: 22),

                    // ── Akun ─────────────────────────────────────────────────
                    const _SectionHeader('AKUN'),
                    const SizedBox(height: 8),
                    _MenuCard(
                      children: [
                        _MenuRow(
                          icon: Icons.logout_rounded,
                          title: 'Keluar dari Akun',
                          subtitle: user?.email ?? 'Tutup sesi perangkat ini',
                          isDanger: true,
                          onTap: _handleLogout,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
          },
        ),
      ),
    );
  }
}

class _StoreMark extends StatelessWidget {
  final String? logoUrl;

  const _StoreMark({this.logoUrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: logoUrl != null && logoUrl!.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: logoUrl!,
              fit: BoxFit.cover,
              memCacheWidth: 120,
              placeholder: (_, __) => _monogram(),
              errorWidget: (_, __, ___) => _monogram(),
            )
          : _monogram(),
    );
  }

  Widget _monogram() => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'M',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 18,
            height: 2.5,
            decoration: BoxDecoration(
              color: AppColors.amber,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ],
      );
}

class _MetricCell extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlight;

  const _MetricCell({
    required this.label,
    required this.value,
    this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: highlight ?? Colors.white,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Color(0xFF94A3B8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          color: AppColors.slate500,
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final List<Widget> children;

  const _MenuCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 56,
                endIndent: 16,
                color: AppColors.border,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final bool isDanger;
  final VoidCallback onTap;

  const _MenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.isDanger = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isDanger ? AppColors.danger : AppColors.navy;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isDanger ? const Color(0xFFFEF2F2) : AppColors.paper,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDanger
                      ? AppColors.danger.withValues(alpha: 0.15)
                      : AppColors.border,
                ),
              ),
              child: Icon(icon, size: 18, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDanger ? AppColors.danger : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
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
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: isDanger
                  ? AppColors.danger.withValues(alpha: 0.6)
                  : AppColors.slate400,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickTileData {
  final IconData icon;
  final String? svgAsset;
  final String label;
  final String meta;
  final String? badgeText;
  final Color? dotColor;
  final bool isAlert;
  final VoidCallback onTap;

  const _QuickTileData({
    required this.icon,
    this.svgAsset,
    required this.label,
    required this.meta,
    this.badgeText,
    this.dotColor,
    this.isAlert = false,
    required this.onTap,
  });
}

class _QuickTile extends StatelessWidget {
  final _QuickTileData data;

  const _QuickTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final iconColor = data.isAlert ? AppColors.danger : AppColors.navy;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: data.onTap,
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: data.isAlert
                  ? AppColors.danger.withValues(alpha: 0.25)
                  : AppColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: data.isAlert
                          ? const Color(0xFFFEF2F2)
                          : const Color(0xFFF8F9FC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: data.isAlert
                            ? AppColors.danger.withValues(alpha: 0.18)
                            : AppColors.border,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: data.svgAsset != null
                        ? SvgPicture.asset(
                            data.svgAsset!,
                            width: 26,
                            height: 26,
                            fit: BoxFit.contain,
                          )
                        : Icon(data.icon, size: 20, color: iconColor),
                  ),
                  if (data.badgeText != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        data.badgeText!,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    )
                  else if (data.dotColor != null)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(top: 4, right: 2),
                      decoration: BoxDecoration(
                        color: data.dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data.label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    data.meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: data.isAlert
                          ? AppColors.danger
                          : AppColors.slate500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu ringkasan Piutang / Kasbon pelanggan di Home agar pemilik toko
/// langsung memantau total tagihan berjalan & 1-ketuk menuju daftar kasbon.
class _ReceivablesSummaryCard extends StatelessWidget {
  const _ReceivablesSummaryCard({
    required this.totalReceivables,
    required this.customersCount,
    required this.openCount,
    required this.onTap,
  });

  final double totalReceivables;
  final int customersCount;
  final int openCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasDebt = totalReceivables > 0;
    final accent = hasDebt ? AppColors.danger : AppColors.green;
    final softBg = hasDebt ? const Color(0xFFFEF2F2) : AppColors.greenSoft;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: hasDebt
                  ? AppColors.danger.withValues(alpha: 0.25)
                  : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: softBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 21,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Flexible(
                          child: Text(
                            'Piutang / Kasbon',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.slate500,
                            ),
                          ),
                        ),
                        if (hasDebt) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: softBg,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '$customersCount org',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatRupiah(totalReceivables),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: hasDebt ? AppColors.danger : AppColors.ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Text(
                      hasDebt
                          ? '$openCount nota belum lunas · Ketuk untuk tagih'
                          : 'Semua transaksi pelanggan sudah lunas',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: hasDebt ? softBg : AppColors.slate50,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      hasDebt ? 'Tagih' : 'Lihat',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: hasDebt ? accent : AppColors.navy,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: hasDebt ? accent : AppColors.navy,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu highlight lebar (full-width) untuk layanan Pulsa, Token PLN & PPOB
/// agar teks lega, mudah disentuh kasir, dan grid operasional tetap simetris 3×3.
class _PpobHighlightCard extends StatelessWidget {
  const _PpobHighlightCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.navy,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: AppColors.amber.withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  size: 24,
                  color: AppColors.amber,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pulsa, Token PLN & PPOB',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.25,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Jual pulsa, paket data, listrik & e-wallet',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFCBD5E1),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 17,
                  color: AppColors.amber,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
