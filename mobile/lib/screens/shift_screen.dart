import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../utils/currency.dart';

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
  List<ShiftItem> _recentShifts = [];
  String? _error;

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

  Future<void> _load({bool silent = false}) async {
    if (_inFlight) {
      _pendingReload = true;
      return;
    }
    _inFlight = true;

    final showSpinner = !silent || (_activeShift == null && _recentShifts.isEmpty && _error == null);
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get('/shifts/current');
      final active = res['active_shift'] is Map<String, dynamic>
          ? ShiftItem.fromJson(res['active_shift'] as Map<String, dynamic>)
          : null;
      final recent = ((res['recent_shifts'] as List?) ?? [])
          .map((e) => ShiftItem.fromJson(e as Map<String, dynamic>))
          .toList();

      if (!mounted) return;
      setState(() {
        _error = null;
        _activeShift = active;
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

  Future<void> _openStartDialog() async {
    final ctrl = TextEditingController(text: '100000');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buka Shift Kasir'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Modal Awal Kas (Rp)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mulai Shift'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final startingCash = double.tryParse(ctrl.text) ?? 0;
    try {
      await context.read<AuthProvider>().api.post(
        '/shifts/start',
        data: {'starting_cash': startingCash},
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Shift berhasil dimulai!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _openCloseDialog(ShiftItem shift) async {
    final cashCtrl = TextEditingController(
      text: (shift.expectedCash ?? shift.startingCash).round().toString(),
    );
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tutup Shift Kasir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Estimasi Kas Laci: ${formatRupiah(shift.expectedCash ?? shift.startingCash)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: cashCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Kas Aktual di Laci (Rp)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tutup Shift'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final actualCash = double.tryParse(cashCtrl.text) ?? 0;
    try {
      await context.read<AuthProvider>().api.post(
        '/shifts/${shift.id}/close',
        data: {'actual_cash': actualCash, 'notes': notesCtrl.text.trim()},
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Shift berhasil ditutup!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shift Kasir'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_activeShift != null)
                        Card(
                          color: const Color(0xFFECFDF5),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'SHIFT SEDANG AKTIF',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF047857),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                    'Mulai: ${formatDateTime(_activeShift!.startTime)}'),
                                Text(
                                    'Modal Awal: ${formatRupiah(_activeShift!.startingCash)}'),
                                Text(
                                    'Estimasi Kas: ${formatRupiah(_activeShift!.expectedCash ?? _activeShift!.startingCash)}'),
                                Text(
                                    'Transaksi: ${_activeShift!.transactionsCount} (${formatRupiah(_activeShift!.transactionsTotal)})'),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.red.shade600,
                                  ),
                                  icon: const Icon(Icons.lock_clock),
                                  label: const Text('Tutup Shift'),
                                  onPressed: () =>
                                      _openCloseDialog(_activeShift!),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                const Icon(Icons.schedule, size: 42),
                                const SizedBox(height: 8),
                                const Text(
                                  'Belum Ada Shift Aktif',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Buka shift kasir untuk mulai mencatat transaksi hari ini.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  icon: const Icon(Icons.play_arrow),
                                  label: const Text('Buka Shift Sekarang'),
                                  onPressed: _openStartDialog,
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 20),
                      const Text(
                        'Riwayat Shift',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._recentShifts.map(
                        (s) => Card(
                          elevation: 0.5,
                          child: ListTile(
                            title: Text(
                              '${s.cashierName} • ${s.isOpen ? 'Aktif' : 'Selesai'}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              'Mulai: ${formatDateTime(s.startTime)}\nTransaksi: ${s.transactionsCount} (${formatRupiah(s.transactionsTotal)})',
                            ),
                            isThreeLine: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
