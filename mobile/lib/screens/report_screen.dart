import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../widgets/expense_sheet.dart';

class ReportScreen extends StatefulWidget {
  final String initialPeriod;
  final int initialTab;

  const ReportScreen({
    super.key,
    this.initialPeriod = 'today',
    this.initialTab = 0,
  });

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  static const _periods = [
    ('today', 'Hari Ini'),
    ('7days', '7 Hari'),
    ('30days', '30 Hari'),
    ('month', 'Bulan Ini'),
  ];

  final Map<String, Map<String, dynamic>> _cache = {};
  late String _period = widget.initialPeriod;
  late int _sectionTab = widget.initialTab;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(period: _period);
  }

  Future<void> _load({required String period, bool force = false}) async {
    if (!force && _cache.containsKey(period)) {
      setState(() {
        _period = period;
        _loading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _period = period;
      _loading = true;
      _error = null;
    });

    try {
      final res = await context.read<AuthProvider>().api.get(
        '/reports',
        query: {'period': period},
      );
      if (!mounted) return;
      _cache[period] = res;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Map<String, dynamic>? get _data => _cache[_period];

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final summary = (data?['summary'] as Map<String, dynamic>?) ?? const {};
    final revenue = (summary['total_revenue'] as num?)?.toDouble() ?? 0;
    final totalCogs = (summary['total_cogs'] as num?)?.toDouble() ?? 0;
    final grossProfit =
        (summary['gross_profit'] as num?)?.toDouble() ?? (revenue - totalCogs);
    final totalExpenses = (summary['total_expenses'] as num?)?.toDouble() ?? 0;
    final netProfit = (summary['net_profit'] as num?)?.toDouble() ??
        (grossProfit - totalExpenses);
    final voidedCount = (summary['voided_count'] as num?)?.toInt() ?? 0;
    final voidedTotal = (summary['voided_total'] as num?)?.toDouble() ?? 0;
    final totalTrx = (summary['total_transactions'] as num?)?.toInt() ?? 0;
    final avgTrx = (summary['avg_transaction'] as num?)?.toDouble() ?? 0;
    final totalDiscount = (summary['total_discount'] as num?)?.toDouble() ?? 0;

    final paymentBreakdown = ((data?['payment_breakdown'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final topProducts = ((data?['top_products'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final daily = ((data?['daily'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final rawSeries = ((data?['chart_series'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final chartSeries = rawSeries.isNotEmpty
        ? rawSeries
        : daily.reversed
            .map(
              (d) => <String, dynamic>{
                'key': (d['date'] ?? '').toString(),
                'label': _shortDate((d['date'] ?? '').toString()),
                'full_label': (d['date'] ?? '').toString(),
                'count': d['count'] ?? 0,
                'revenue': d['revenue'] ?? 0,
              },
            )
            .toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text(
          'Laporan Penjualan',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
        actions: [
          IconButton(
            tooltip: 'Segarkan',
            icon: const Icon(Icons.refresh_rounded, size: 21),
            onPressed: () => _load(period: _period, force: true),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              // Filter Periode
              SizedBox(
                height: 54,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  itemCount: _periods.length,
                  separatorBuilder: (ctx, i) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final (key, label) = _periods[idx];
                    final selected = _period == key;
                    return Material(
                      color: selected ? AppColors.orange : Colors.white,
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: selected ? AppColors.orange : AppColors.border,
                        ),
                      ),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => _load(period: key),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: Center(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? Colors.white
                                    : AppColors.slate600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: _loading && data == null
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.orange,
                        ),
                      )
                    : _error != null && data == null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    size: 40,
                                    color: AppColors.danger,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.slate600,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  FilledButton(
                                    onPressed: () =>
                                        _load(period: _period, force: true),
                                    child: const Text('Coba Lagi'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            color: AppColors.orange,
                            onRefresh: () => _load(period: _period, force: true),
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                              children: [
                                // Hero Summary Card
                                _SummaryHeroCard(
                                  dateRange: data != null
                                      ? '${data['start_date']} s/d ${data['end_date']}'
                                      : '',
                                  revenue: revenue,
                                  totalTrx: totalTrx,
                                  avgTrx: avgTrx,
                                  totalDiscount: totalDiscount,
                                ),
                                const SizedBox(height: 12),
                                // Laba Bersih Riil (P&L) + Pengeluaran
                                _NetProfitCard(
                                  totalCogs: totalCogs,
                                  grossProfit: grossProfit,
                                  totalExpenses: totalExpenses,
                                  netProfit: netProfit,
                                  voidedCount: voidedCount,
                                  voidedTotal: voidedTotal,
                                  onAddExpense: () async {
                                    final saved = await showAddExpenseSheet(
                                      context,
                                      attachToActiveShift: false,
                                      title: 'Catat Pengeluaran Operasional',
                                      subtitle:
                                          'Biaya listrik, sewa, gaji, atau keperluan toko lainnya.',
                                    );
                                    if (saved && mounted) {
                                      _load(period: _period, force: true);
                                    }
                                  },
                                ),
                                const SizedBox(height: 14),
                                // Grafik Penjualan Interaktif
                                _RevenueChartCard(
                                  period: _period,
                                  series: chartSeries,
                                ),
                                const SizedBox(height: 16),
                                // Sub-tab Switcher (Metode Bayar | Produk Terlaris | Rekap Harian)
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: AppColors.slate100,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    children: [
                                      _SectionTabPill(
                                        label: 'Metode Bayar',
                                        selected: _sectionTab == 0,
                                        onTap: () =>
                                            setState(() => _sectionTab = 0),
                                      ),
                                      _SectionTabPill(
                                        label: 'Terlaris',
                                        selected: _sectionTab == 1,
                                        onTap: () =>
                                            setState(() => _sectionTab = 1),
                                      ),
                                      _SectionTabPill(
                                        label: 'Harian',
                                        selected: _sectionTab == 2,
                                        onTap: () =>
                                            setState(() => _sectionTab = 2),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (_sectionTab == 0)
                                  _PaymentBreakdownSection(
                                    items: paymentBreakdown,
                                    totalRevenue: revenue,
                                  )
                                else if (_sectionTab == 1)
                                  _TopProductsSection(items: topProducts)
                                else
                                  _DailyRecapSection(items: daily),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NetProfitCard extends StatelessWidget {
  const _NetProfitCard({
    required this.totalCogs,
    required this.grossProfit,
    required this.totalExpenses,
    required this.netProfit,
    required this.voidedCount,
    required this.voidedTotal,
    required this.onAddExpense,
  });

  final double totalCogs;
  final double grossProfit;
  final double totalExpenses;
  final double netProfit;
  final int voidedCount;
  final double voidedTotal;
  final VoidCallback onAddExpense;

  @override
  Widget build(BuildContext context) {
    final isNegative = netProfit < 0;
    final profitColor = isNegative ? AppColors.danger : AppColors.green;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LABA BERSIH RIIL',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: AppColors.slate500,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Omzet − HPP Modal − Pengeluaran',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.slate400,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onAddExpense,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.navy,
                  backgroundColor: AppColors.slate50,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text(
                  'Kas Keluar',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${isNegative ? '-' : ''}${formatRupiah(netProfit.abs())}',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: profitColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _PnlMiniCol(
                  label: 'HPP Modal',
                  value: formatRupiah(totalCogs),
                ),
              ),
              Expanded(
                child: _PnlMiniCol(
                  label: 'Laba Kotor',
                  value: formatRupiah(grossProfit),
                ),
              ),
              Expanded(
                child: _PnlMiniCol(
                  label: 'Pengeluaran',
                  value: formatRupiah(totalExpenses),
                  valueColor:
                      totalExpenses > 0 ? AppColors.danger : AppColors.ink,
                ),
              ),
            ],
          ),
          if (voidedCount > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$voidedCount transaksi dibatalkan (Void) senilai ${formatRupiah(voidedTotal)}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.danger,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PnlMiniCol extends StatelessWidget {
  const _PnlMiniCol({
    required this.label,
    required this.value,
    this.valueColor = AppColors.ink,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.slate500),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryHeroCard extends StatelessWidget {
  final String dateRange;
  final double revenue;
  final int totalTrx;
  final double avgTrx;
  final double totalDiscount;

  const _SummaryHeroCard({
    required this.dateRange,
    required this.revenue,
    required this.totalTrx,
    required this.avgTrx,
    required this.totalDiscount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'TOTAL OMZET',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFCBD5E1),
                  letterSpacing: 0.7,
                ),
              ),
              const Spacer(),
              if (dateRange.isNotEmpty)
                Text(
                  dateRange,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF94A3B8),
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            formatRupiah(revenue),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.6,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _HeroMetric(label: 'Transaksi', value: '$totalTrx'),
              const SizedBox(width: 8),
              _HeroMetric(label: 'Rata-rata', value: formatRupiah(avgTrx)),
              const SizedBox(width: 8),
              _HeroMetric(label: 'Diskon', value: formatRupiah(totalDiscount)),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  final String label;
  final String value;

  const _HeroMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: Color(0xFFCBD5E1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _shortDate(String raw) {
  final parts = raw.split('-');
  if (parts.length == 3) return '${parts[2]}/${parts[1]}';
  return raw;
}

String _compactRupiah(double value) {
  if (value >= 1000000) {
    final jt = value / 1000000;
    return '${jt.toStringAsFixed(jt >= 10 ? 0 : 1).replaceAll('.', ',')}jt';
  }
  if (value >= 1000) {
    final rb = value / 1000;
    return '${rb.toStringAsFixed(rb >= 100 ? 0 : 0)}rb';
  }
  return value.toStringAsFixed(0);
}

class _RevenueChartCard extends StatefulWidget {
  final String period;
  final List<Map<String, dynamic>> series;

  const _RevenueChartCard({
    required this.period,
    required this.series,
  });

  @override
  State<_RevenueChartCard> createState() => _RevenueChartCardState();
}

class _RevenueChartCardState extends State<_RevenueChartCard> {
  static const _ink = AppColors.ink;
  static const _forest = AppColors.navy;
  static const _paper = AppColors.paper;

  bool _isLineMode = false;
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant _RevenueChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period ||
        oldWidget.series.length != widget.series.length) {
      _selectedIndex = null;
    }
  }

  void _selectAt(double localX, double width) {
    final n = widget.series.length;
    if (n == 0 || width <= 0) return;
    final idx = ((localX / width) * n).floor().clamp(0, n - 1);
    if (_selectedIndex != idx) {
      setState(() => _selectedIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.series
        .map(
          (row) => _ChartPoint(
            label: (row['label'] ?? '').toString(),
            fullLabel: (row['full_label'] ?? row['label'] ?? '').toString(),
            revenue: (row['revenue'] as num?)?.toDouble() ?? 0,
            count: (row['count'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();

    final maxRev = points.fold<double>(0, (m, p) => math.max(m, p.revenue));
    final hasData = points.isNotEmpty && maxRev > 0;
    final activeIdx = _selectedIndex != null && _selectedIndex! < points.length
        ? _selectedIndex!
        : (hasData
            ? points.indexWhere((p) => p.revenue == maxRev)
            : null);
    final activePoint = activeIdx != null && activeIdx >= 0
        ? points[activeIdx]
        : null;

    final subtitle = widget.period == 'today'
        ? 'Per 3 jam hari ini'
        : widget.period == '7days'
            ? 'Tren 7 hari terakhir'
            : widget.period == '30days'
                ? 'Tren 30 hari terakhir'
                : 'Tren bulan ini';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Grafik Penjualan',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: _paper,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ChartModeBtn(
                      icon: Icons.bar_chart_rounded,
                      tooltip: 'Grafik Batang',
                      selected: !_isLineMode,
                      onTap: () => setState(() => _isLineMode = false),
                    ),
                    _ChartModeBtn(
                      icon: Icons.show_chart_rounded,
                      tooltip: 'Grafik Garis',
                      selected: _isLineMode,
                      onTap: () => setState(() => _isLineMode = true),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (hasData && activePoint != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _paper,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Text(
                    activePoint.fullLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatRupiah(activePoint.revenue),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${activePoint.count} trx',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _forest,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (!hasData)
            Container(
              height: 140,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _paper,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Belum ada transaksi pada periode ini',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.slate500,
                ),
              ),
            )
          else
            SizedBox(
              height: 176,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Y-axis labels
                  SizedBox(
                    width: 44,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 24, top: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _compactRupiah(maxRev),
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.slate400,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            _compactRupiah(maxRev / 2),
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.slate400,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const Text(
                            '0',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.slate400,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (ctx, c) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) =>
                            _selectAt(d.localPosition.dx, c.maxWidth),
                        onHorizontalDragUpdate: (d) =>
                            _selectAt(d.localPosition.dx, c.maxWidth),
                        child: CustomPaint(
                          size: Size(c.maxWidth, 176),
                          painter: _RevenueChartPainter(
                            points: points,
                            maxValue: maxRev,
                            selectedIndex: activeIdx,
                            isLineMode: _isLineMode,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ChartModeBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  const _ChartModeBtn({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x12000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Icon(
            icon,
            size: 16,
            color: selected
                ? AppColors.navy
                : AppColors.slate400,
          ),
        ),
      ),
    );
  }
}

class _ChartPoint {
  final String label;
  final String fullLabel;
  final double revenue;
  final int count;

  const _ChartPoint({
    required this.label,
    required this.fullLabel,
    required this.revenue,
    required this.count,
  });
}

class _RevenueChartPainter extends CustomPainter {
  final List<_ChartPoint> points;
  final double maxValue;
  final int? selectedIndex;
  final bool isLineMode;

  const _RevenueChartPainter({
    required this.points,
    required this.maxValue,
    required this.selectedIndex,
    required this.isLineMode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || maxValue <= 0) return;

    const topPad = 8.0;
    const bottomPad = 24.0;
    final chartH = size.height - topPad - bottomPad;
    final chartW = size.width;
    if (chartH <= 0 || chartW <= 0) return;

    // Subtle horizontal gridlines
    final gridPaint = Paint()
      ..color = const Color(0xFFEAECEF)
      ..strokeWidth = 1;
    for (final frac in const [0.0, 0.5, 1.0]) {
      final y = topPad + chartH * (1 - frac);
      canvas.drawLine(Offset(0, y), Offset(chartW, y), gridPaint);
    }

    final n = points.length;
    final slotW = chartW / n;

    if (!isLineMode) {
      final barW = (slotW * 0.56).clamp(5.0, 26.0);
      for (var i = 0; i < n; i++) {
        final frac = (points[i].revenue / maxValue).clamp(0.0, 1.0);
        final h = math.max(frac * chartH, points[i].revenue > 0 ? 4.0 : 1.5);
        final cx = slotW * i + slotW / 2;
        final isSelected = i == selectedIndex;
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(cx - barW / 2, topPad + chartH - h, barW, h),
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        );
        final paint = Paint()
          ..color = points[i].revenue <= 0
              ? const Color(0xFFE5E7EB)
              : isSelected
                  ? AppColors.orange
                  : AppColors.navy.withValues(alpha: 0.82);
        canvas.drawRRect(rect, paint);
      }
    } else {
      final offsets = <Offset>[];
      for (var i = 0; i < n; i++) {
        final cx = slotW * i + slotW / 2;
        final frac = (points[i].revenue / maxValue).clamp(0.0, 1.0);
        final y = topPad + chartH * (1 - frac);
        offsets.add(Offset(cx, y));
      }

      final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (var i = 1; i < offsets.length; i++) {
        final prev = offsets[i - 1];
        final curr = offsets[i];
        final midX = (prev.dx + curr.dx) / 2;
        linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }

      final areaPath = Path.from(linePath)
        ..lineTo(offsets.last.dx, topPad + chartH)
        ..lineTo(offsets.first.dx, topPad + chartH)
        ..close();

      canvas.drawPath(
        areaPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.navy.withValues(alpha: 0.2),
              AppColors.navy.withValues(alpha: 0.01),
            ],
          ).createShader(Rect.fromLTWH(0, topPad, chartW, chartH)),
      );

      canvas.drawPath(
        linePath,
        Paint()
          ..color = AppColors.navy
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );

      if (selectedIndex != null && selectedIndex! < offsets.length) {
        final sel = offsets[selectedIndex!];
        canvas.drawLine(
          Offset(sel.dx, topPad),
          Offset(sel.dx, topPad + chartH),
          Paint()
            ..color = AppColors.orange.withValues(alpha: 0.35)
            ..strokeWidth = 1.2,
        );
        canvas.drawCircle(sel, 5.5, Paint()..color = Colors.white);
        canvas.drawCircle(sel, 4, Paint()..color = AppColors.orange);
      }
    }

    // X-axis labels (intelligently thinned so they never collide)
    final step = n <= 8 ? 1 : (n / 5).ceil();
    for (var i = 0; i < n; i++) {
      final show = i == 0 || i == n - 1 || i % step == 0 || i == selectedIndex;
      if (!show) continue;
      // Avoid crowding next to last label
      if (i != n - 1 && i > n - 1 - step && i != selectedIndex) continue;

      final tp = TextPainter(
        text: TextSpan(
          text: points[i].label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: i == selectedIndex ? FontWeight.w700 : FontWeight.w500,
            color: i == selectedIndex
                ? AppColors.orange
                : AppColors.slate500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final cx = slotW * i + slotW / 2;
      final dx =
          (cx - tp.width / 2).clamp(0.0, math.max(0.0, chartW - tp.width)).toDouble();
      tp.paint(canvas, Offset(dx, topPad + chartH + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _RevenueChartPainter old) =>
      old.points != points ||
      old.maxValue != maxValue ||
      old.selectedIndex != selectedIndex ||
      old.isLineMode != isLineMode;
}

class _SectionTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SectionTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.navy : AppColors.slate500,
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentBreakdownSection extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final double totalRevenue;

  const _PaymentBreakdownSection({
    required this.items,
    required this.totalRevenue,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const _EmptyReportBox(
        icon: Icons.payments_outlined,
        title: 'Belum ada transaksi pada periode ini',
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Builder(
                builder: (_) {
                  final item = items[i];
                  final name = (item['name'] ?? 'Lainnya').toString();
                  final count = (item['count'] as num?)?.toInt() ?? 0;
                  final total = (item['total'] as num?)?.toDouble() ?? 0;
                  final ratio = totalRevenue > 0
                      ? (total / totalRevenue).clamp(0.0, 1.0)
                      : 0.0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                          Text(
                            formatRupiah(total),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.orange,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '$count transaksi',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.slate500,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${(ratio * 100).toStringAsFixed(0)}%',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.slate600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 6,
                          backgroundColor: AppColors.slate100,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.orange,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TopProductsSection extends StatelessWidget {
  final List<Map<String, dynamic>> items;

  const _TopProductsSection({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const _EmptyReportBox(
        icon: Icons.leaderboard_outlined,
        title: 'Belum ada penjualan produk pada periode ini',
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: i < 3 ? AppColors.orangeSoft : AppColors.slate100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '#${i + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: i < 3 ? AppColors.orange : AppColors.slate600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (items[i]['name'] ?? '-').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                        Text(
                          '${items[i]['total_qty'] ?? 0} terjual',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.slate500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupiah(
                      (items[i]['total_sales'] as num?)?.toDouble() ?? 0,
                    ),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DailyRecapSection extends StatelessWidget {
  final List<Map<String, dynamic>> items;

  const _DailyRecapSection({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const _EmptyReportBox(
        icon: Icons.calendar_today_outlined,
        title: 'Belum ada rekap harian pada periode ini',
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (items[i]['date'] ?? '-').toString(),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                        Text(
                          '${items[i]['count'] ?? 0} transaksi',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.slate500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatRupiah(
                      (items[i]['revenue'] as num?)?.toDouble() ?? 0,
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.green,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyReportBox extends StatelessWidget {
  final IconData icon;
  final String title;

  const _EmptyReportBox({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: AppColors.slate400),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.slate600,
            ),
          ),
        ],
      ),
    );
  }
}
