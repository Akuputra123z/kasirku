import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';

class _PpobProduct {
  final int id;
  final String sku;
  final String name;
  final String category;
  final String brand;
  final double sellerPrice;
  final double sellingPrice;
  final String description;

  const _PpobProduct({
    required this.id,
    required this.sku,
    required this.name,
    required this.category,
    required this.brand,
    required this.sellerPrice,
    required this.sellingPrice,
    required this.description,
  });

  factory _PpobProduct.fromJson(Map<String, dynamic> j) => _PpobProduct(
        id: (j['id'] as num).toInt(),
        sku: (j['buyer_sku_code'] ?? '') as String,
        name: (j['product_name'] ?? '') as String,
        category: (j['category'] ?? '') as String,
        brand: (j['brand'] ?? '') as String,
        sellerPrice: (j['seller_price'] as num?)?.toDouble() ?? 0,
        sellingPrice: (j['selling_price'] as num?)?.toDouble() ?? 0,
        description: (j['description'] ?? '') as String,
      );
}

class _PpobTx {
  final int id;
  final String orderNumber;
  final String productName;
  final String category;
  final String brand;
  final String customerNo;
  final String? customerName;
  final double sellingPrice;
  final double markup;
  final String paymentMethod;
  final String status;
  final String? sn;
  final String? message;
  final String? createdAt;

  const _PpobTx({
    required this.id,
    required this.orderNumber,
    required this.productName,
    required this.category,
    required this.brand,
    required this.customerNo,
    this.customerName,
    required this.sellingPrice,
    required this.markup,
    required this.paymentMethod,
    required this.status,
    this.sn,
    this.message,
    this.createdAt,
  });

  factory _PpobTx.fromJson(Map<String, dynamic> j) => _PpobTx(
        id: (j['id'] as num).toInt(),
        orderNumber: (j['order_number'] ?? '') as String,
        productName: (j['product_name'] ?? '') as String,
        category: (j['category'] ?? '') as String,
        brand: (j['brand'] ?? '') as String,
        customerNo: (j['customer_no'] ?? '') as String,
        customerName: j['customer_name'] as String?,
        sellingPrice: (j['selling_price'] as num?)?.toDouble() ?? 0,
        markup: (j['markup'] as num?)?.toDouble() ?? 0,
        paymentMethod: (j['payment_method'] ?? 'Tunai') as String,
        status: (j['digiflazz_status'] ?? 'Pending') as String,
        sn: j['digiflazz_sn'] as String?,
        message: j['digiflazz_message'] as String?,
        createdAt: j['created_at'] as String?,
      );
}

class PpobScreen extends StatefulWidget {
  const PpobScreen({super.key});

  @override
  State<PpobScreen> createState() => _PpobScreenState();
}

class _PpobScreenState extends State<PpobScreen> {
  static const _tabular = [FontFeature.tabularFigures()];

  int _tab = 0; // 0: Beli, 1: Riwayat
  bool _loading = true;
  bool _syncing = false;
  bool _checkingPln = false;
  String? _error;

  bool _configured = false;
  bool _canManage = false;
  bool _isDevelopment = true;
  String _username = '';
  int _markupAmount = 1500;
  String _plnInquirySku = '';
  double? _balance;

  String _selectedCategory = 'Pulsa';
  String _selectedBrand = 'Semua';
  String? _detectedOperator;
  String? _plnCustomerName;
  String? _plnPower;

  List<String> _categories = const ['Pulsa', 'Data', 'PLN', 'E-Money', 'Voucher'];
  List<String> _brands = const [];
  List<_PpobProduct> _products = const [];
  List<_PpobTx> _transactions = const [];

  final _targetCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _targetCtrl.dispose();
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

  String? _detectIndonesianOperator(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    String normalized = digits;
    if (normalized.startsWith('62')) {
      normalized = '0${normalized.substring(2)}';
    }
    if (normalized.length < 4) return null;
    final p4 = normalized.substring(0, 4);

    const telkomsel = {
      '0811', '0812', '0813', '0821', '0822', '0823', '0852', '0853',
    };
    const byu = {'0851'};
    const indosat = {'0814', '0815', '0816', '0855', '0856', '0857', '0858'};
    const xl = {'0817', '0818', '0819', '0859', '0877', '0878'};
    const axis = {'0831', '0832', '0833', '0838'};
    const tri = {'0895', '0896', '0897', '0898', '0899'};
    const smartfren = {
      '0881', '0882', '0883', '0884', '0885', '0886', '0887', '0888', '0889',
    };

    if (telkomsel.contains(p4)) return 'TELKOMSEL';
    if (byu.contains(p4)) return 'BY.U';
    if (indosat.contains(p4)) return 'INDOSAT';
    if (xl.contains(p4)) return 'XL';
    if (axis.contains(p4)) return 'AXIS';
    if (tri.contains(p4)) return 'TRI';
    if (smartfren.contains(p4)) return 'SMARTFREN';
    return null;
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final api = context.read<AuthProvider>().api;
      final results = await Future.wait([
        api.get('/ppob/settings'),
        api.get(
          '/ppob/products',
          query: {
            'category': _selectedCategory,
            if (_selectedBrand != 'Semua') 'brand': _selectedBrand,
          },
        ),
        api.get('/ppob/transactions'),
      ]);

      final cfg = results[0];
      final prodRes = results[1];
      final txRes = results[2];

      final cats = ((prodRes['categories'] as List?) ?? [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
      final mergedCats = <String>{
        'Pulsa',
        'Data',
        'PLN',
        'E-Money',
        'Voucher',
        ...cats,
        'Semua',
      }.toList();

      if (!mounted) return;
      setState(() {
        _configured = cfg['configured'] == true;
        _canManage = cfg['can_manage'] == true;
        _username = (cfg['username'] ?? '') as String;
        _isDevelopment = cfg['is_development'] != false;
        _markupAmount = (cfg['markup_amount'] as num?)?.toInt() ?? 1500;
        _plnInquirySku = (cfg['pln_inquiry_sku'] ?? '') as String;
        _balance = (cfg['balance'] as num?)?.toDouble();

        _categories = mergedCats;
        _brands = ((prodRes['brands'] as List?) ?? [])
            .map((e) => e.toString())
            .toList();
        _products = ((prodRes['products'] as List?) ?? [])
            .map((e) => _PpobProduct.fromJson(e as Map<String, dynamic>))
            .toList();
        _transactions = ((txRes['transactions'] as List?) ?? [])
            .map((e) => _PpobTx.fromJson(e as Map<String, dynamic>))
            .toList();
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _loadProductsOnly() async {
    try {
      final api = context.read<AuthProvider>().api;
      final prodRes = await api.get(
        '/ppob/products',
        query: {
          'category': _selectedCategory,
          if (_selectedBrand != 'Semua') 'brand': _selectedBrand,
        },
      );
      if (!mounted) return;
      setState(() {
        _brands = ((prodRes['brands'] as List?) ?? [])
            .map((e) => e.toString())
            .toList();
        _products = ((prodRes['products'] as List?) ?? [])
            .map((e) => _PpobProduct.fromJson(e as Map<String, dynamic>))
            .toList();
      });
    } catch (e) {
      _toast(e.toString(), isError: true);
    }
  }

  Future<void> _syncPrices() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final res = await context.read<AuthProvider>().api.post('/ppob/sync');
      await _loadAll(silent: true);
      _toast(res['message'] as String? ?? 'Daftar harga Digiflazz diperbarui.');
    } catch (e) {
      _toast(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _checkPln() async {
    final no = _targetCtrl.text.trim();
    if (no.length < 6) {
      _toast('Masukkan nomor meter / ID Pelanggan PLN terlebih dahulu.', isError: true);
      return;
    }
    setState(() => _checkingPln = true);
    try {
      final res = await context.read<AuthProvider>().api.post(
        '/ppob/inquiry-pln',
        data: {'customer_no': no},
      );
      if (!mounted) return;
      setState(() {
        _plnCustomerName = res['customer_name'] as String?;
        _plnPower = res['segment_power'] as String?;
      });
      if (_plnCustomerName == null || _plnCustomerName!.isEmpty) {
        _toast(
          res['message'] as String? ?? 'ID Pelanggan PLN tidak ditemukan.',
          isError: true,
        );
      }
    } catch (e) {
      _toast(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _checkingPln = false);
    }
  }

  Future<void> _refreshTx(_PpobTx tx) async {
    try {
      final res = await context
          .read<AuthProvider>()
          .api
          .post('/ppob/transactions/${tx.id}/refresh');
      await _loadAll(silent: true);
      _toast(res['message'] as String? ?? 'Status diperbarui.');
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

  Future<void> _openDigiflazzConfigSheet() async {
    final formKey = GlobalKey<FormState>();
    final userCtrl = TextEditingController(text: _username);
    final keyCtrl = TextEditingController();
    final markupCtrl = TextEditingController(text: '$_markupAmount');
    final plnSkuCtrl = TextEditingController(text: _plnInquirySku);
    bool isDev = _isDevelopment;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> save() async {
            if (!(formKey.currentState?.validate() ?? false) || saving) return;
            setSheetState(() => saving = true);
            try {
              final res = await context.read<AuthProvider>().api.put(
                '/ppob/settings',
                data: {
                  'username': userCtrl.text.trim(),
                  if (keyCtrl.text.trim().isNotEmpty)
                    'api_key': keyCtrl.text.trim(),
                  'is_development': isDev,
                  'markup_amount': int.tryParse(markupCtrl.text.trim()) ?? 1500,
                  'pln_inquiry_sku': plnSkuCtrl.text.trim(),
                },
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadAll(silent: true);
              _toast(
                res['message'] as String? ?? 'Akun Digiflazz tersimpan.',
              );
            } catch (e) {
              if (ctx.mounted) setSheetState(() => saving = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _SheetWrap(
            title: 'Pengaturan Digiflazz Toko',
            subtitle: 'Kredensial disimpan terenkripsi khusus toko Anda',
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: userCtrl,
                    decoration: _inputDec(
                      'Username Digiflazz',
                      hint: 'Dari menu Atur Koneksi → API',
                    ),
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? 'Username Digiflazz wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: keyCtrl,
                    obscureText: true,
                    decoration: _inputDec(
                      _configured
                          ? 'API Key Baru (Kosongkan jika tetap)'
                          : 'API Key Digiflazz (Production / Dev)',
                      hint: 'Salin dari dashboard Digiflazz',
                    ),
                    validator: (v) {
                      if (!_configured && (v == null || v.trim().length < 6)) {
                        return 'API Key wajib diisi';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: markupCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: _inputDec(
                      'Margin Keuntungan Default',
                      prefixText: 'Rp ',
                      hint: '1500',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: plnSkuCtrl,
                    decoration: _inputDec(
                      'SKU Cek ID PLN Berbayar (Opsional)',
                      hint: 'Contoh: cekpln (fallback jika cek gratis gangguan)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.navy,
                    title: const Text(
                      'Mode Sandbox / Development',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    subtitle: const Text(
                      'Matikan jika memakai Production Key untuk transaksi nyata',
                      style: TextStyle(fontSize: 12, color: AppColors.slate500),
                    ),
                    value: isDev,
                    onChanged: (v) => setSheetState(() => isDev = v),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: saving ? null : save,
                      child: saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Simpan & Uji Koneksi',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      userCtrl.dispose();
      keyCtrl.dispose();
      markupCtrl.dispose();
      plnSkuCtrl.dispose();
    });
  }

  Future<void> _openPurchaseSheet(_PpobProduct product) async {
    final target = _targetCtrl.text.trim();
    if (target.length < 6) {
      _toast('Masukkan nomor HP / ID Pelanggan tujuan terlebih dahulu.', isError: true);
      return;
    }

    final priceCtrl = TextEditingController(
      text: product.sellingPrice.toStringAsFixed(0),
    );
    String paymentMethod = 'Tunai';
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final sellPrice =
              double.tryParse(priceCtrl.text.trim()) ?? product.sellingPrice;
          final profit = sellPrice - product.sellerPrice;

          Future<void> process() async {
            if (submitting) return;
            if (sellPrice < product.sellerPrice) {
              _toast(
                'Harga jual tidak boleh lebih rendah dari modal (${formatRupiah(product.sellerPrice)}).',
                isError: true,
              );
              return;
            }
            setSheetState(() => submitting = true);
            try {
              final res = await context.read<AuthProvider>().api.post(
                '/ppob/purchase',
                data: {
                  'buyer_sku_code': product.sku,
                  'customer_no': target,
                  if (_plnCustomerName != null)
                    'customer_name': _plnCustomerName,
                  'selling_price': sellPrice,
                  'payment_method': paymentMethod,
                },
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadAll(silent: true);
              if (res['transaction'] is Map<String, dynamic> && mounted) {
                final tx = _PpobTx.fromJson(
                  res['transaction'] as Map<String, dynamic>,
                );
                _showTxDetailSheet(tx);
              } else {
                _toast(res['message'] as String? ?? 'Transaksi diproses.');
              }
            } catch (e) {
              if (ctx.mounted) setSheetState(() => submitting = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _SheetWrap(
            title: 'Konfirmasi Pembelian',
            subtitle: '${product.brand} · ${product.category}',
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
                  child: Column(
                    children: [
                      _KvRow('Produk', product.name),
                      const SizedBox(height: 6),
                      _KvRow('Nomor Tujuan', target),
                      if (_plnCustomerName != null) ...[
                        const SizedBox(height: 6),
                        _KvRow(
                          'Pelanggan PLN',
                          '$_plnCustomerName${_plnPower != null ? ' ($_plnPower)' : ''}',
                        ),
                      ],
                      const SizedBox(height: 6),
                      _KvRow('Harga Modal', formatRupiah(product.sellerPrice)),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: _inputDec('Harga Jual ke Pembeli', prefixText: 'Rp '),
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: 8),
                Text(
                  'Estimasi keuntungan: ${formatRupiah(profit.clamp(0, double.infinity))}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: profit >= 0 ? AppColors.green : AppColors.danger,
                    fontFeatures: _tabular,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: ['Tunai', 'QRIS', 'Transfer'].map((m) {
                    final active = paymentMethod == m;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: m == 'Transfer' ? 0 : 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setSheetState(() => paymentMethod = m),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: active ? AppColors.navy : AppColors.paper,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active ? AppColors.navy : AppColors.border,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              m,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: submitting ? null : process,
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Proses Sekarang · ${formatRupiah(sellPrice)}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), priceCtrl.dispose);
  }

  void _showTxDetailSheet(_PpobTx tx) {
    final isSuccess = tx.status.toLowerCase() == 'sukses';
    final isFailed = tx.status.toLowerCase() == 'gagal';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SheetWrap(
        title: 'Struk Transaksi PPOB',
        subtitle: tx.orderNumber,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isSuccess
                    ? AppColors.greenSoft
                    : isFailed
                        ? const Color(0xFFFEF2F2)
                        : AppColors.orangeSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    isSuccess
                        ? Icons.check_circle_rounded
                        : isFailed
                            ? Icons.cancel_rounded
                            : Icons.schedule_rounded,
                    color: isSuccess
                        ? AppColors.green
                        : isFailed
                            ? AppColors.danger
                            : AppColors.amberDeep,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Status: ${tx.status}${tx.message != null && tx.message!.isNotEmpty ? ' · ${tx.message}' : ''}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isSuccess
                            ? AppColors.green
                            : isFailed
                                ? AppColors.danger
                                : AppColors.amberDeep,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _KvRow('Produk', tx.productName),
            const SizedBox(height: 8),
            _KvRow('Nomor Tujuan', tx.customerNo),
            if (tx.customerName != null && tx.customerName!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _KvRow('Nama Pelanggan', tx.customerName!),
            ],
            const SizedBox(height: 8),
            _KvRow('Total Bayar', formatRupiah(tx.sellingPrice)),
            const SizedBox(height: 8),
            _KvRow('Metode', tx.paymentMethod),
            if (tx.sn != null && tx.sn!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SN / TOKEN',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppColors.slate500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      tx.sn!,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                if (!isSuccess && !isFailed)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _refreshTx(tx);
                      },
                      child: const Text('Cek Status'),
                    ),
                  ),
                if (!isSuccess && !isFailed) const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      final text = [
                        'STRUK PPOB MEJAKAS',
                        'No: ${tx.orderNumber}',
                        'Produk: ${tx.productName}',
                        'Tujuan: ${tx.customerNo}',
                        'Status: ${tx.status}',
                        if (tx.sn != null && tx.sn!.isNotEmpty)
                          'SN/Token: ${tx.sn}',
                        'Total: ${formatRupiah(tx.sellingPrice)}',
                      ].join('\n');
                      await Clipboard.setData(ClipboardData(text: text));
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        _toast('Struk PPOB disalin — siap kirim ke WhatsApp!');
                      }
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Salin Struk'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPln = _selectedCategory.toLowerCase() == 'pln';

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        title: const Text(
          'Pulsa & PPOB',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        actions: [
          if (_canManage)
            IconButton(
              tooltip: 'Pengaturan Digiflazz',
              icon: const Icon(Icons.settings_outlined, size: 21),
              onPressed: _openDigiflazzConfigSheet,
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
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _loadAll,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: AppColors.navy,
                  onRefresh: _loadAll,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildBalanceCard(),
                              const SizedBox(height: 16),

                              // ── Segmented Tabs ──────────────────────────────
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Row(
                                  children: [
                                    _TabBtn(
                                      label: 'Beli Produk',
                                      selected: _tab == 0,
                                      onTap: () => setState(() => _tab = 0),
                                    ),
                                    _TabBtn(
                                      label:
                                          'Riwayat (${_transactions.length})',
                                      selected: _tab == 1,
                                      onTap: () => setState(() => _tab = 1),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              if (_tab == 0)
                                _buildBuySection(isPln)
                              else
                                _buildHistorySection(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildBalanceCard() {
    if (!_configured) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.bolt_rounded, color: AppColors.navy, size: 22),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Hubungkan Akun Digiflazz Toko',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Masukkan Username & API Key Digiflazz milik toko Anda untuk menjual Pulsa, Paket Data, dan Token PLN langsung dari kasir.',
              style: TextStyle(fontSize: 12.5, color: AppColors.slate500),
            ),
            const SizedBox(height: 14),
            if (_canManage)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _openDigiflazzConfigSheet,
                icon: const Icon(Icons.link_rounded, size: 18),
                label: const Text('Hubungkan Digiflazz'),
              )
            else
              const Text(
                'Minta Pemilik / Admin toko untuk menghubungkan akun Digiflazz.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.amberDeep,
                ),
              ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                'SALDO DIGIFLAZZ',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: Color(0xFF94A3B8),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _isDevelopment ? 'SANDBOX' : 'PRODUCTION',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.amber,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _balance != null ? formatRupiah(_balance!) : '—',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              fontFeatures: _tabular,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _syncing ? null : _syncPrices,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: _syncing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.sync_rounded, size: 16),
                  label: Text(
                    _syncing ? 'Menyinkron...' : 'Sync Harga',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (_canManage) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openDigiflazzConfigSheet,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text(
                      'Atur Akun',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBuySection(bool isPln) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Category chips
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final cat = _categories[i];
              final selected =
                  cat.toLowerCase() == _selectedCategory.toLowerCase();
              return InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  setState(() {
                    _selectedCategory = cat;
                    _selectedBrand = 'Semua';
                    _plnCustomerName = null;
                    _plnPower = null;
                  });
                  _loadProductsOnly();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.navy : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected ? AppColors.navy : AppColors.border,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.slate600,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // Target Number Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _targetCtrl,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        fontFeatures: _tabular,
                      ),
                      decoration: _inputDec(
                        isPln ? 'Nomor Meter / ID Pelanggan PLN' : 'Nomor HP Tujuan',
                        hint: isPln ? 'Contoh: 530000000001' : '0812xxxxxxxx',
                      ),
                      onChanged: (v) {
                        if (!isPln) {
                          final detected = _detectIndonesianOperator(v);
                          if (detected != _detectedOperator) {
                            setState(() {
                              _detectedOperator = detected;
                              if (detected != null &&
                                  _brands.any(
                                    (b) =>
                                        b.toUpperCase() ==
                                        detected.toUpperCase(),
                                  )) {
                                _selectedBrand = _brands.firstWhere(
                                  (b) =>
                                      b.toUpperCase() ==
                                      detected.toUpperCase(),
                                );
                              }
                            });
                            if (detected != null) _loadProductsOnly();
                          }
                        }
                      },
                    ),
                  ),
                  if (isPln) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _checkingPln ? null : _checkPln,
                        child: _checkingPln
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Cek ID'),
                      ),
                    ),
                  ],
                ],
              ),
              if (_detectedOperator != null && !isPln) ...[
                const SizedBox(height: 8),
                Text(
                  'Operator terdeteksi: $_detectedOperator',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.green,
                  ),
                ),
              ],
              if (_plnCustomerName != null && isPln) ...[
                const SizedBox(height: 8),
                Text(
                  'PLN: $_plnCustomerName${_plnPower != null ? ' · $_plnPower' : ''}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.green,
                  ),
                ),
              ],
            ],
          ),
        ),

        // Brand filter chips
        if (_brands.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: ['Semua', ..._brands].map((b) {
                final active = b == _selectedBrand;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      setState(() => _selectedBrand = b);
                      _loadProductsOnly();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: active ? AppColors.orangeSoft : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: active
                              ? AppColors.orangeBorder
                              : AppColors.border,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        b,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: active ? AppColors.ink : AppColors.slate600,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 14),

        // Product list
        if (_products.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.bolt_outlined,
                  size: 34,
                  color: AppColors.slate400,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Belum ada daftar produk PPOB',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Tekan "Sync Harga" di atas setelah akun Digiflazz terhubung untuk menarik daftar Pulsa, Data & PLN.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.slate500),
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
                for (var i = 0; i < _products.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: AppColors.border,
                    ),
                  InkWell(
                    onTap: () => _openPurchaseSheet(_products[i]),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _products[i].name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_products[i].brand} · Modal ${formatRupiah(_products[i].sellerPrice)}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.slate500,
                                    fontFeatures: _tabular,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            formatRupiah(_products[i].sellingPrice),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                              fontFeatures: _tabular,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: AppColors.slate400,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHistorySection() {
    if (_transactions.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: const Column(
          children: [
            Icon(Icons.history_rounded, size: 32, color: AppColors.slate400),
            SizedBox(height: 8),
            Text(
              'Belum ada transaksi PPOB',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < _transactions.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: AppColors.border,
              ),
            _buildTxRow(_transactions[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildTxRow(_PpobTx tx) {
    final isSuccess = tx.status.toLowerCase() == 'sukses';
    final isFailed = tx.status.toLowerCase() == 'gagal';

    return InkWell(
      onTap: () => _showTxDetailSheet(tx),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          tx.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isSuccess
                              ? AppColors.greenSoft
                              : isFailed
                                  ? const Color(0xFFFEF2F2)
                                  : AppColors.orangeSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tx.status,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isSuccess
                                ? AppColors.green
                                : isFailed
                                    ? AppColors.danger
                                    : AppColors.amberDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${tx.customerNo} · ${formatDateTime(tx.createdAt)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate500,
                    ),
                  ),
                  if (tx.sn != null && tx.sn!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'SN: ${tx.sn}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.navy,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              formatRupiah(tx.sellingPrice),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
                fontFeatures: _tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TabBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.navy : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.slate600,
            ),
          ),
        ),
      ),
    );
  }
}

class _KvRow extends StatelessWidget {
  final String label;
  final String value;
  const _KvRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: AppColors.slate500),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _SheetWrap extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _SheetWrap({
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
          maxWidth: 540,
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
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 16.5,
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
