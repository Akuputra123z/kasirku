import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../utils/form_feedback.dart';
import '../widgets/expense_sheet.dart';

class ShiftScreen extends StatefulWidget {
  const ShiftScreen({super.key, this.isActive = true});

  final bool isActive;

  @override
  State<ShiftScreen> createState() => _ShiftScreenState();
}

class _ShiftScreenState extends State<ShiftScreen> with WidgetsBindingObserver {
  late final PosProvider _posProvider;
  int _lastTransactionRevision = 0;
  bool _loading = true;
  bool _inFlight = false;
  bool _pendingReload = false;
  ShiftItem? _activeShift;
  double _activeShiftExpensesTotal = 0;
  List<Map<String, dynamic>> _activeShiftExpenses = [];
  List<ShiftItem> _recentShifts = [];
  String? _error;

  static const _tabular = [FontFeature.tabularFigures()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _posProvider = context.read<PosProvider>();
    _lastTransactionRevision = _posProvider.transactionRevision;
    _posProvider.addListener(_onPosChanged);
    _load();
  }

  @override
  void didUpdateWidget(covariant ShiftScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _load(silent: true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isActive) {
      _load(silent: true);
    }
  }

  void _onPosChanged() {
    if (_posProvider.transactionRevision != _lastTransactionRevision) {
      _lastTransactionRevision = _posProvider.transactionRevision;
      _load(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _posProvider.removeListener(_onPosChanged);
    super.dispose();
  }

  void _toast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: isError ? AppColors.danger : AppColors.navy,
        ),
      );
  }

  Future<void> _load({bool silent = false}) async {
    if (_inFlight) {
      _pendingReload = true;
      return;
    }
    _inFlight = true;

    final showSpinner =
        !silent ||
        (_activeShift == null && _recentShifts.isEmpty && _error == null);
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get('/shifts/current');
      final activeMap = res['active_shift'] is Map<String, dynamic>
          ? res['active_shift'] as Map<String, dynamic>
          : null;
      final active = activeMap != null ? ShiftItem.fromJson(activeMap) : null;
      final expTotal = (activeMap?['expenses_total'] as num?)?.toDouble() ?? 0;
      final expList = ((activeMap?['expenses'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final recent = ((res['recent_shifts'] as List?) ?? [])
          .map((e) => ShiftItem.fromJson(e as Map<String, dynamic>))
          .toList();

      if (!mounted) return;
      setState(() {
        _error = null;
        _activeShift = active;
        _activeShiftExpensesTotal = expTotal;
        _activeShiftExpenses = expList;
        _recentShifts = recent;
      });
      _posProvider.setActiveShift(active);
    } catch (e) {
      if (!mounted) return;
      if (!silent || (_activeShift == null && _recentShifts.isEmpty)) {
        setState(() => _error = e.toString());
      }
    } finally {
      _inFlight = false;
      if (mounted) setState(() => _loading = false);
      if (_pendingReload && mounted) {
        _pendingReload = false;
        _load(silent: true);
      }
    }
  }

  Future<void> _openAddExpense() async {
    final saved = await showAddExpenseSheet(context);
    if (saved && mounted) {
      _toast('Kas keluar berhasil dicatat.');
      await _load(silent: true);
    }
  }

  Future<void> _deleteExpense(int id) async {
    try {
      await context.read<AuthProvider>().api.delete('/shifts/expenses/$id');
      if (mounted) {
        _toast('Catatan kas keluar dihapus.');
        await _load(silent: true);
      }
    } catch (e) {
      _toast(e.toString(), isError: true);
    }
  }

  InputDecoration _inputDec(String label, {String? hint, String? prefixText}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefixText,
      filled: true,
      fillColor: AppColors.paper,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.navy, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Future<void> _openStartSheet() async {
    final ctrl = TextEditingController(text: '100000');
    bool submitting = false;
    String? formError;
    const presets = [0, 100000, 200000, 500000];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> submit() async {
            if (submitting) return;
            final raw = ctrl.text.trim();
            final parsed = double.tryParse(raw);
            if (raw.isEmpty || parsed == null || parsed < 0) {
              setSheetState(() {
                formError =
                    'Masukkan nominal modal awal yang valid (minimal Rp 0).';
              });
              return;
            }
            setSheetState(() {
              submitting = true;
              formError = null;
            });
            final startingCash = parsed;
            try {
              await context.read<AuthProvider>().api.post(
                '/shifts/start',
                data: {'starting_cash': startingCash},
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await _load();
              _toast('Shift kasir berhasil dimulai.');
            } catch (e) {
              if (ctx.mounted) setSheetState(() => submitting = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _ShiftBottomSheet(
            title: 'Buka Shift Kasir',
            subtitle: 'Masukkan jumlah uang modal awal di laci kasir',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: ctrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    fontFeatures: _tabular,
                  ),
                  decoration: _inputDec(
                    'Modal Awal Kas',
                    prefixText: 'Rp ',
                  ),
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: presets.map((amount) {
                    final active =
                        (int.tryParse(ctrl.text.trim()) ?? -1) == amount;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        ctrl.text = '$amount';
                        ctrl.selection = TextSelection.collapsed(
                          offset: ctrl.text.length,
                        );
                        setSheetState(() {});
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: active ? AppColors.navy : AppColors.paper,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: active ? AppColors.navy : AppColors.border,
                          ),
                        ),
                        child: Text(
                          formatRupiah(amount),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : AppColors.ink,
                            fontFeatures: _tabular,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                if (formError != null) FormErrorBanner(message: formError!),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: submitting ? null : submit,
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Mulai Shift Sekarang',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), ctrl.dispose);
  }

  Future<void> _openCloseSheet(ShiftItem shift) async {
    final expected = shift.expectedCash ?? shift.startingCash;
    final cashCtrl = TextEditingController(text: expected.round().toString());
    final notesCtrl = TextEditingController();
    bool submitting = false;
    String? formError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final actual = double.tryParse(cashCtrl.text.trim()) ?? 0;
          final diff = actual - expected;
          final isMatch = diff.abs() < 1;
          final isSurplus = diff > 0;

          Future<void> submit() async {
            if (submitting) return;
            final raw = cashCtrl.text.trim();
            final parsed = double.tryParse(raw);
            if (raw.isEmpty || parsed == null || parsed < 0) {
              setSheetState(() {
                formError =
                    'Masukkan jumlah uang tunai aktual di laci yang valid (minimal Rp 0).';
              });
              return;
            }
            setSheetState(() {
              submitting = true;
              formError = null;
            });
            try {
              await context.read<AuthProvider>().api.post(
                '/shifts/${shift.id}/close',
                data: {
                  'actual_cash': actual,
                  'notes': notesCtrl.text.trim(),
                },
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await _load();
              _toast('Shift berhasil ditutup.');
            } catch (e) {
              if (ctx.mounted) setSheetState(() => submitting = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _ShiftBottomSheet(
            title: 'Tutup Shift Kasir',
            subtitle: 'Hitung uang tunai aktual di laci sebelum menutup shift',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ESTIMASI KAS LACI',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: AppColors.slate500,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Modal awal + transaksi tunai',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.slate500,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        formatRupiah(expected),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: cashCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    fontFeatures: _tabular,
                  ),
                  decoration: _inputDec(
                    'Kas Aktual di Laci',
                    prefixText: 'Rp ',
                  ),
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: isMatch
                        ? AppColors.greenSoft
                        : isSurplus
                            ? AppColors.orangeSoft
                            : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isMatch
                            ? 'Kas laci sesuai'
                            : isSurplus
                                ? 'Selisih lebih'
                                : 'Selisih kurang',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isMatch
                              ? AppColors.green
                              : isSurplus
                                  ? AppColors.amberDeep
                                  : AppColors.danger,
                        ),
                      ),
                      Text(
                        isMatch
                            ? 'Rp 0'
                            : '${isSurplus ? '+' : '-'}${formatRupiah(diff.abs())}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          fontFeatures: _tabular,
                          color: isMatch
                              ? AppColors.green
                              : isSurplus
                                  ? AppColors.amberDeep
                                  : AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: _inputDec(
                    'Catatan Shift (Opsional)',
                    hint: 'Contoh: Pengeluaran beli es batu Rp 10.000',
                  ),
                ),
                const SizedBox(height: 20),
                if (formError != null) FormErrorBanner(message: formError!),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: submitting ? null : submit,
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Konfirmasi Tutup Shift',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      cashCtrl.dispose();
      notesCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        title: const Text(
          'Shift Kasir',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh_rounded, size: 21),
            onPressed: _load,
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.navy),
            )
          : _error != null
              ? _ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  color: AppColors.navy,
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_activeShift != null) ...[
                                _ActiveShiftHeroCard(
                                  shift: _activeShift!,
                                  expensesTotal: _activeShiftExpensesTotal,
                                  onAddExpense: _openAddExpense,
                                  onCloseShift: () =>
                                      _openCloseSheet(_activeShift!),
                                ),
                                if (_activeShiftExpenses.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  _ShiftExpensesCard(
                                    expenses: _activeShiftExpenses,
                                    onDelete: _deleteExpense,
                                  ),
                                ],
                              ] else
                                _NoShiftCard(onStartShift: _openStartSheet),
                              const SizedBox(height: 24),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(left: 4),
                                    child: Text(
                                      'RIWAYAT SHIFT',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.0,
                                        color: AppColors.slate500,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${_recentShifts.length} sesi',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.slate500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (_recentShifts.isEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 32,
                                    horizontal: 20,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: const Column(
                                    children: [
                                      Icon(
                                        Icons.history_rounded,
                                        size: 30,
                                        color: AppColors.slate400,
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        'Belum ada riwayat shift',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Riwayat buka dan tutup kasir akan tampil di sini.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.slate500,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      for (var i = 0;
                                          i < _recentShifts.length;
                                          i++) ...[
                                        if (i > 0)
                                          const Divider(
                                            height: 1,
                                            indent: 16,
                                            endIndent: 16,
                                            color: AppColors.border,
                                          ),
                                        _ShiftHistoryRow(
                                          shift: _recentShifts[i],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _ActiveShiftHeroCard extends StatelessWidget {
  final ShiftItem shift;
  final double expensesTotal;
  final VoidCallback onAddExpense;
  final VoidCallback onCloseShift;

  const _ActiveShiftHeroCard({
    required this.shift,
    required this.expensesTotal,
    required this.onAddExpense,
    required this.onCloseShift,
  });

  static const _tabular = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final expected = shift.expectedCash ?? shift.startingCash;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color: Color(0xFF34D399),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'SHIFT AKTIF',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                formatDateTime(shift.startTime),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Estimasi Kas Laci',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatRupiah(expected),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: Colors.white,
              fontFeatures: _tabular,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _HeroMetric(
                    label: 'Modal Awal',
                    value: formatRupiah(shift.startingCash),
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: _HeroMetric(
                      label: 'Penjualan',
                      value: formatRupiah(shift.transactionsTotal),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: _HeroMetric(
                      label: 'Kas Keluar',
                      value: formatRupiah(expensesTotal),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onAddExpense,
                    icon: const Icon(
                      Icons.outbox_rounded,
                      size: 17,
                      color: AppColors.amber,
                    ),
                    label: const Text(
                      'Kas Keluar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.danger,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onCloseShift,
                    icon: const Icon(Icons.lock_outline_rounded, size: 17),
                    label: const Text(
                      'Tutup Shift',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShiftExpensesCard extends StatelessWidget {
  const _ShiftExpensesCard({
    required this.expenses,
    required this.onDelete,
  });

  final List<Map<String, dynamic>> expenses;
  final ValueChanged<int> onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'KAS KELUAR SHIFT INI',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: AppColors.slate500,
                  ),
                ),
                Text(
                  '${expenses.length} catatan',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.slate500,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          ...expenses.map((e) {
            final id = (e['id'] as num?)?.toInt() ?? 0;
            final category = (e['category'] ?? 'Operasional') as String;
            final notes = (e['notes'] ?? '-') as String;
            final amount = (e['amount'] as num?)?.toDouble() ?? 0;
            return ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 2,
              ),
              title: Text(
                notes,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              subtitle: Text(
                category,
                style: const TextStyle(fontSize: 11.5, color: AppColors.slate500),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '-${formatRupiah(amount)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.danger,
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.slate400,
                    ),
                    tooltip: 'Hapus',
                    visualDensity: VisualDensity.compact,
                    onPressed: id > 0 ? () => onDelete(id) : null,
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  final String label;
  final String value;

  const _HeroMetric({required this.label, required this.value});

  static const _tabular = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: Colors.white.withValues(alpha: 0.65),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            fontFeatures: _tabular,
          ),
        ),
      ],
    );
  }
}

class _NoShiftCard extends StatelessWidget {
  final VoidCallback onStartShift;

  const _NoShiftCard({required this.onStartShift});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(
                  Icons.schedule_rounded,
                  size: 22,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Belum Ada Shift Aktif',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Buka shift untuk mencatat modal awal & transaksi kasir.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.navy,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onStartShift,
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text(
                'Buka Shift Sekarang',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShiftHistoryRow extends StatelessWidget {
  final ShiftItem shift;

  const _ShiftHistoryRow({required this.shift});

  static const _tabular = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final expected = shift.expectedCash ?? shift.startingCash;
    final actual = shift.actualCash;
    final diff = actual != null ? actual - expected : null;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        shift.cashierName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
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
                        color: shift.isOpen
                            ? AppColors.greenSoft
                            : AppColors.slate100,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        shift.isOpen ? 'Aktif' : 'Selesai',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: shift.isOpen
                              ? AppColors.green
                              : AppColors.slate600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                formatRupiah(shift.transactionsTotal),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  fontFeatures: _tabular,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  shift.endTime != null
                      ? '${formatDateTime(shift.startTime)} – ${formatDateTime(shift.endTime)}'
                      : 'Mulai ${formatDateTime(shift.startTime)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.slate500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${shift.transactionsCount} transaksi',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slate500,
                  fontFeatures: _tabular,
                ),
              ),
            ],
          ),
          if (!shift.isOpen && actual != null && diff != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.paper,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Modal ${formatRupiah(shift.startingCash)} · Aktual ${formatRupiah(actual)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.slate600,
                        fontFeatures: _tabular,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    diff.abs() < 1
                        ? 'Pas'
                        : '${diff > 0 ? '+' : '-'}${formatRupiah(diff.abs())}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: _tabular,
                      color: diff.abs() < 1
                          ? AppColors.green
                          : diff > 0
                              ? AppColors.amberDeep
                              : AppColors.danger,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (shift.notes != null && shift.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Catatan: ${shift.notes!.trim()}',
              style: const TextStyle(
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                color: AppColors.slate500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShiftBottomSheet extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _ShiftBottomSheet({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.slate500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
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
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    18,
                    20,
                    MediaQuery.of(context).viewInsets.bottom + 24,
                  ),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 36,
              color: AppColors.danger,
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, color: AppColors.slate600),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
