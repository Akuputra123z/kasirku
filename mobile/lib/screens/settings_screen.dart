import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../services/receipt_printer_service.dart';
import '../utils/currency.dart';
import 'scanner_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _printer = ReceiptPrinterService();
  String? _savedPrinterName;
  bool _printerBusy = false;
  double _todayRevenue = 0;
  int _todayCount = 0;
  int _lowStockCount = 0;

  @override
  void initState() {
    super.initState();
    _loadInfo();
  }

  Future<void> _loadInfo() async {
    final printerName = await _printer.getSavedPrinterName();
    if (!mounted) return;
    setState(() => _savedPrinterName = printerName);

    try {
      final res = await context.read<AuthProvider>().api.get('/dashboard');
      if (!mounted) return;
      setState(() {
        _todayRevenue = (res['today_revenue'] as num?)?.toDouble() ?? 0;
        _todayCount = (res['today_transactions'] as num?)?.toInt() ?? 0;
        _lowStockCount = (res['low_stock_count'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {}
  }

  Future<void> _configureQrisViaCamera() async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const ScannerScreen(
          title: 'Scan QRIS Statis Toko',
          subtitle: 'Scan kertas/gambar QRIS statis milik toko Anda',
        ),
      ),
    );
    if (scanned == null || !mounted) return;
    await _saveQrisPayload(scanned);
  }

  Future<void> _configureQrisManual() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tempel Kode QRIS Statis'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: '00020101021126...',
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
            child: const Text('Simpan QRIS'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _saveQrisPayload(ctrl.text);
    }
  }

  Future<void> _saveQrisPayload(String payload) async {
    try {
      final auth = context.read<AuthProvider>();
      final res = await auth.api.post(
        '/store/qris',
        data: {'qris_static_payload': payload.trim()},
      );
      if (auth.store != null) {
        final updated = auth.store!.copyWith(
          qrisConfigured: res['qris_configured'] == true,
          qrisMerchantName: res['qris_merchant_name'] as String?,
          qrisMerchantCity: res['qris_merchant_city'] as String?,
        );
        auth.updateStore(updated);
        if (mounted) context.read<PosProvider>().setStore(updated);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message'] as String? ?? 'QRIS berhasil disimpan!',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  Future<void> _selectBluetoothPrinter() async {
    if (_printerBusy) return;
    setState(() => _printerBusy = true);

    try {
      final devices = await _printer.getPairedPrinters();
      if (!mounted) return;
      setState(() => _printerBusy = false);

      if (devices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak ada printer Bluetooth yang ter-pair. Pair printer thermal terlebih dahulu lewat Pengaturan Bluetooth HP Anda.',
            ),
          ),
        );
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Pilih Printer Thermal Bluetooth',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'Menampilkan perangkat Bluetooth yang sudah di-pair di HP.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 8),
              ...devices.map(
                (d) => ListTile(
                  leading: const Icon(Icons.print),
                  title: Text(d.name.isNotEmpty ? d.name : 'Printer Bluetooth'),
                  subtitle: Text(d.macAdress),
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (!mounted) return;
                    setState(() => _printerBusy = true);
                    try {
                      final ok = await _printer.connectAndSave(d);
                      if (!mounted) return;
                      if (ok) {
                        setState(() => _savedPrinterName = d.name);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Terhubung ke ${d.name}')),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Gagal terhubung ke ${d.name}. Pastikan printer menyala dan dekat dengan HP.',
                            ),
                            backgroundColor: Colors.red.shade700,
                          ),
                        );
                      }
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.toString()),
                          backgroundColor: Colors.red.shade700,
                        ),
                      );
                    } finally {
                      if (mounted) setState(() => _printerBusy = false);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _printerBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _forgetPrinter() async {
    if (_printerBusy) return;
    setState(() => _printerBusy = true);
    try {
      await _printer.disconnectAndForget();
      if (!mounted) return;
      setState(() => _savedPrinterName = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Printer tersimpan dihapus.')),
      );
    } finally {
      if (mounted) setState(() => _printerBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final store = auth.store;

    return Scaffold(
      appBar: AppBar(title: const Text('Toko & Pengaturan')),
      body: RefreshIndicator(
        onRefresh: _loadInfo,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(
                    (store?.name.isNotEmpty == true ? store!.name[0] : 'K')
                        .toUpperCase(),
                  ),
                ),
                title: Text(
                  store?.name ?? '-',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${auth.user?.name ?? '-'} (${auth.user?.storeRole ?? '-'})\n${auth.user?.email ?? ''}',
                ),
                isThreeLine: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Penjualan Hari Ini',
                              style: TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(
                            formatRupiah(_todayRevenue),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text('$_todayCount transaksi',
                              style: const TextStyle(fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Stok Menipis (≤5)',
                              style: TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(
                            '$_lowStockCount produk',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: _lowStockCount > 0
                                  ? Colors.orange.shade800
                                  : Colors.green.shade700,
                            ),
                          ),
                          const Text('Cek stok berkala',
                              style: TextStyle(fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.qr_code_2, color: Color(0xFF059669)),
                        SizedBox(width: 8),
                        Text(
                          'QRIS Statis Dinamis (POS)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      store?.qrisConfigured == true
                          ? 'Aktif: ${store!.qrisMerchantName ?? 'Merchant QRIS'}${store.qrisMerchantCity?.isNotEmpty == true ? ' (${store.qrisMerchantCity})' : ''}'
                          : 'Belum diatur. Scan QRIS statis toko agar nominal otomatis terisi saat checkout.',
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          icon: const Icon(Icons.qr_code_scanner, size: 18),
                          label: const Text('Scan QRIS Toko'),
                          onPressed: _configureQrisViaCamera,
                        ),
                        OutlinedButton(
                          onPressed: _configureQrisManual,
                          child: const Text('Tempel Kode'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.bluetooth, color: Colors.blue),
                        SizedBox(width: 8),
                        Text(
                          'Printer Thermal Bluetooth',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _savedPrinterName != null
                          ? 'Printer tersimpan: $_savedPrinterName'
                          : 'Belum ada printer dipilih.',
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          icon: _printerBusy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.search, size: 18),
                          label: Text(
                            _savedPrinterName != null
                                ? 'Ganti Printer'
                                : 'Pilih Printer',
                          ),
                          onPressed:
                              _printerBusy ? null : _selectBluetoothPrinter,
                        ),
                        if (_savedPrinterName != null && store != null)
                          OutlinedButton.icon(
                            icon: const Icon(Icons.print, size: 18),
                            label: const Text('Tes Cetak'),
                            onPressed: _printerBusy
                                ? null
                                : () async {
                                    setState(() => _printerBusy = true);
                                    try {
                                      await _printer.printTest(store);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content:
                                                Text('Tes cetak dikirim!'),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(e.toString()),
                                            backgroundColor:
                                                Colors.red.shade700,
                                          ),
                                        );
                                      }
                                    } finally {
                                      if (mounted) {
                                        setState(() => _printerBusy = false);
                                      }
                                    }
                                  },
                          ),
                        if (_savedPrinterName != null)
                          TextButton.icon(
                            icon: const Icon(Icons.link_off, size: 18),
                            label: const Text('Putuskan'),
                            onPressed: _printerBusy ? null : _forgetPrinter,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.logout),
              label: const Text('Keluar dari Akun'),
              onPressed: () => auth.logout(),
            ),
          ],
        ),
      ),
    );
  }
}
