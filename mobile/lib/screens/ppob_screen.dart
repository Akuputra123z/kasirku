import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/local_notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../utils/form_feedback.dart';
import '../utils/ppob_target_validator.dart';
import '../widgets/payment_success_overlay.dart';

class _PpobProduct {
  final int id;
  final String sku;
  final String name;
  final String category;
  final String brand;
  final String type;
  final double sellerPrice;
  final double sellingPrice;

  const _PpobProduct({
    required this.id,
    required this.sku,
    required this.name,
    required this.category,
    required this.brand,
    required this.type,
    required this.sellerPrice,
    required this.sellingPrice,
  });

  bool get isBill => type.toLowerCase() == 'bill';

  factory _PpobProduct.fromJson(Map<String, dynamic> j) => _PpobProduct(
        id: (j['id'] as num).toInt(),
        sku: (j['buyer_sku_code'] ?? '') as String,
        name: (j['product_name'] ?? '') as String,
        category: (j['category'] ?? '') as String,
        brand: (j['brand'] ?? '') as String,
        type: (j['type'] ?? 'topup').toString(),
        sellerPrice: (j['seller_price'] as num?)?.toDouble() ?? 0,
        sellingPrice: (j['selling_price'] as num?)?.toDouble() ?? 0,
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

class _WalletLedger {
  final int id;
  final String type; // topup | debit | refund | adjustment
  final double amount;
  final double balanceAfter;
  final String status; // pending | completed | failed
  final String? paymentMethod;
  final Map<String, dynamic>? paymentPayload;
  final String? notes;
  final String? createdAt;

  const _WalletLedger({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    required this.status,
    this.paymentMethod,
    this.paymentPayload,
    this.notes,
    this.createdAt,
  });

  factory _WalletLedger.fromJson(Map<String, dynamic> j) => _WalletLedger(
        id: (j['id'] as num).toInt(),
        type: (j['type'] ?? 'debit') as String,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        balanceAfter: (j['balance_after'] as num?)?.toDouble() ?? 0,
        status: (j['status'] ?? 'completed') as String,
        paymentMethod: j['payment_method'] as String?,
        paymentPayload: j['payment_payload'] is Map<String, dynamic>
            ? j['payment_payload'] as Map<String, dynamic>
            : null,
        notes: j['notes'] as String?,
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

  int _tab = 0; // 0: Beli, 1: Riwayat, 2: Mutasi Saldo
  bool _loading = true;
  bool _checkingPln = false;
  String? _error;

  bool _canManage = false;
  int _markupAmount = 1500;
  int _roundStep = 500;
  double _walletBalance = 0;

  String _selectedCategory = 'Pulsa';
  String _selectedBrand = 'Semua';
  String? _detectedOperator;
  String? _plnCustomerName;
  String? _plnPower;
  String? _selectedBillSku;
  bool _showCategoryGrid = true;
  bool _showAllCategories = false;

  List<String> _categories = const [
    'Pulsa',
    'Paket Data',
    'Listrik PLN',
    'Uang Elektronik',
    'Voucher',
  ];
  List<String> _brands = const [];
  List<_PpobProduct> _products = const [];
  List<_PpobTx> _transactions = const [];
  List<_WalletLedger> _ledgers = const [];

  final _targetCtrl = TextEditingController();
  final _zoneCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _targetCtrl.dispose();
    _zoneCtrl.dispose();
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
        api.get('/ppob/wallet/ledgers'),
      ]);

      final cfg = results[0];
      final prodRes = results[1];
      final txRes = results[2];
      final ledgerRes = results[3];

      final cats = ((prodRes['categories'] as List?) ?? [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty && e.toLowerCase() != 'semua')
          .toList();

      // Deduplikasi berdasarkan label tampilan agar tidak pernah muncul 2 ikon sama
      // (mis. 'Data' & 'Paket Data', atau 'PLN' & 'Listrik PLN').
      final seenLabels = <String>{};
      final mergedCats = <String>[];
      final sourceCats = cats.isNotEmpty
          ? cats
          : const [
              'Pulsa',
              'Paket Data',
              'Listrik PLN',
              'Uang Elektronik',
              'Voucher',
            ];
      for (final c in sourceCats) {
        final labelKey = _visualForCategory(c).label.toLowerCase();
        if (seenLabels.add(labelKey)) {
          mergedCats.add(c);
        }
      }

      if (!mounted) return;
      setState(() {
        _canManage = cfg['can_manage'] == true;
        _markupAmount = (cfg['markup_amount'] as num?)?.toInt() ?? 1500;
        _roundStep = (cfg['round_step'] as num?)?.toInt() ?? 500;
        _walletBalance = (cfg['wallet_balance'] as num?)?.toDouble() ?? 0;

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
        _ledgers = ((ledgerRes['ledgers'] as List?) ?? [])
            .map((e) => _WalletLedger.fromJson(e as Map<String, dynamic>))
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

  Future<void> _checkPln() async {
    final validation = validatePpobTarget(
      category: _selectedCategory,
      rawValue: _targetCtrl.text.trim(),
    );
    if (!validation.valid) {
      _toast(
        validation.message.isNotEmpty
            ? validation.message
            : 'Nomor Meter / ID Pelanggan PLN harus 11–12 digit.',
        isError: true,
      );
      return;
    }
    final no = _targetCtrl.text.trim();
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

  Future<void> _syncTopUp(_WalletLedger ledger) async {
    try {
      final res = await context
          .read<AuthProvider>()
          .api
          .post('/ppob/wallet/topup/${ledger.id}/sync');
      await _loadAll(silent: true);
      _toast(res['message'] as String? ?? 'Status pembayaran diperbarui.');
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

  Future<void> _openMarginSheet() async {
    final markupCtrl = TextEditingController(text: '$_markupAmount');
    int selectedRound = _roundStep;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> save() async {
            if (saving) return;
            setSheetState(() => saving = true);
            try {
              final res = await context.read<AuthProvider>().api.put(
                '/ppob/settings',
                data: {
                  'markup_amount': int.tryParse(markupCtrl.text.trim()) ?? 1500,
                  'round_step': selectedRound,
                },
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadAll(silent: true);
              _toast(res['message'] as String? ?? 'Margin tersimpan.');
            } catch (e) {
              if (ctx.mounted) setSheetState(() => saving = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _SheetWrap(
            title: 'Margin Keuntungan Toko',
            subtitle: 'Tambahan keuntungan & pembulatan harga jual PPOB',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: markupCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: _inputDec(
                    'Untung per Transaksi',
                    prefixText: 'Rp ',
                    hint: '1500',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [1000, 1500, 2000, 2500, 3000].map((v) {
                    return ActionChip(
                      label: Text(formatRupiah(v)),
                      onPressed: () {
                        markupCtrl.text = '$v';
                        setSheetState(() {});
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pembulatan Harga Jual (Ke Atas)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: const [
                    (500, 'Kelipatan Rp 500'),
                    (1000, 'Kelipatan Rp 1.000'),
                    (0, 'Tanpa Pembulatan'),
                  ].map((opt) {
                    final active = selectedRound == opt.$1;
                    return ChoiceChip(
                      label: Text(opt.$2),
                      selected: active,
                      onSelected: (_) =>
                          setSheetState(() => selectedRound = opt.$1),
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
                            'Simpan Margin',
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

    Future<void>.delayed(const Duration(milliseconds: 500), markupCtrl.dispose);
  }

  Future<void> _openTopUpSheet() async {
    final amountCtrl = TextEditingController(text: '100000');
    String method = 'qris'; // qris | bank_transfer
    String bank = 'bca';
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> submit() async {
            if (submitting) return;
            final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
            if (amount < 10000) {
              _toast('Minimal isi saldo Rp 10.000.', isError: true);
              return;
            }
            setSheetState(() => submitting = true);
            try {
              final res = await context.read<AuthProvider>().api.post(
                '/ppob/wallet/topup',
                data: {
                  'amount': amount,
                  'payment_method': method,
                  if (method == 'bank_transfer') 'bank': bank,
                },
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadAll(silent: true);
              if (res['topup'] is Map<String, dynamic> && mounted) {
                _showTopUpInstructionSheet(
                  _WalletLedger.fromJson(res['topup'] as Map<String, dynamic>),
                );
              }
            } catch (e) {
              if (ctx.mounted) setSheetState(() => submitting = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _SheetWrap(
            title: 'Isi Saldo Dompet PPOB',
            subtitle: 'Saldo langsung masuk otomatis setelah pembayaran',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    fontFeatures: _tabular,
                  ),
                  decoration: _inputDec('Nominal Isi Saldo', prefixText: 'Rp '),
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [50000, 100000, 200000, 500000].map((v) {
                    return ActionChip(
                      label: Text(formatRupiah(v)),
                      onPressed: () {
                        amountCtrl.text = '$v';
                        setSheetState(() {});
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _ChoicePill(
                        label: 'QRIS Instan',
                        selected: method == 'qris',
                        onTap: () => setSheetState(() => method = 'qris'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ChoicePill(
                        label: 'Transfer VA',
                        selected: method == 'bank_transfer',
                        onTap: () =>
                            setSheetState(() => method = 'bank_transfer'),
                      ),
                    ),
                  ],
                ),
                if (method == 'bank_transfer') ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: ['bca', 'bni', 'bri', 'mandiri'].map((b) {
                      final active = bank == b;
                      return ChoiceChip(
                        label: Text(b.toUpperCase()),
                        selected: active,
                        selectedColor: AppColors.navy,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : AppColors.ink,
                        ),
                        onSelected: (_) => setSheetState(() => bank = b),
                      );
                    }).toList(),
                  ),
                ],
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
                            'Buat Tagihan Isi Saldo',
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

    Future<void>.delayed(const Duration(milliseconds: 500), amountCtrl.dispose);
  }

  void _showTopUpInstructionSheet(_WalletLedger topup) {
    final payload = topup.paymentPayload ?? const <String, dynamic>{};
    final qrUrl = payload['qr_url'] as String?;
    final vaNumber = payload['va_number'] as String?;
    final vaBank = payload['va_bank'] as String?;
    final redirectUrl = payload['redirect_url'] as String?;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SheetWrap(
        title: 'Selesaikan Pembayaran',
        subtitle:
            '${topup.paymentMethod ?? 'Midtrans'} · ${formatRupiah(topup.amount)}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (redirectUrl != null && redirectUrl.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'LINK PEMBAYARAN MIDTRANS',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppColors.slate500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      redirectUrl,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: redirectUrl));
                        _toast('Link pembayaran disalin. Buka di browser untuk bayar.');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Salin Link Pembayaran'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (qrUrl != null && qrUrl.isNotEmpty) ...[
              Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: CachedNetworkImage(
                    imageUrl: qrUrl,
                    width: 220,
                    height: 220,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Scan kode QRIS di atas memakai aplikasi e-wallet atau mobile banking Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: AppColors.slate500),
              ),
            ],
            if (vaNumber != null && vaNumber.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'VIRTUAL ACCOUNT ${(vaBank ?? '').toUpperCase()}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppColors.slate500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            vaNumber,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                              fontFeatures: _tabular,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: vaNumber),
                            );
                            if (ctx.mounted) {
                              _toast('Nomor VA disalin.');
                            }
                          },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _syncTopUp(topup);
                },
                child: const Text(
                  'Saya Sudah Bayar · Cek Status',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openBillInquiryAndPaySheet(
    _PpobProduct product,
    String target,
  ) async {
    // 1. Tampilkan dialog loading saat cek tagihan (`inq-pasca`) ke Digiflazz
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Mengecek tagihan ${product.name}...',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    Map<String, dynamic> bill;
    try {
      bill = await context.read<AuthProvider>().api.post(
        '/ppob/inquiry-bill',
        data: {
          'buyer_sku_code': product.sku,
          'customer_no': target,
        },
      );
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      if (!mounted) return;
      showFormValidationAlert(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        'Cek Tagihan Gagal',
      );
      return;
    }

    if (!mounted) return;

    final refId = (bill['ref_id'] ?? '').toString();
    final customerName = (bill['customer_name'] ?? target).toString();
    final period = bill['period'] as String?;
    final billAmount = (bill['bill_amount'] as num?)?.toDouble() ?? 0;
    final adminFee = (bill['admin_fee'] as num?)?.toDouble() ?? 0;
    final storeCost = (bill['store_cost'] as num?)?.toDouble() ?? 0;
    final defaultSelling = (bill['selling_price'] as num?)?.toDouble() ?? storeCost;

    if (_walletBalance < storeCost) {
      showFormValidationAlert(
        context,
        'Tagihan ${formatRupiah(storeCost)} melebihi saldo dompet PPOB (${formatRupiah(_walletBalance)}). Silakan isi saldo dulu.',
        'Saldo PPOB Kurang',
      );
      _openTopUpSheet();
      return;
    }

    final priceCtrl = TextEditingController(
      text: defaultSelling.toStringAsFixed(0),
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
              double.tryParse(priceCtrl.text.trim()) ?? defaultSelling;
          final profit = sellPrice - storeCost;

          Future<void> payNow() async {
            if (submitting) return;
            if (sellPrice < storeCost) {
              showFormValidationAlert(
                context,
                'Harga jual tidak boleh kurang dari total modal (${formatRupiah(storeCost)}).',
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
                  'customer_name': customerName,
                  'selling_price': sellPrice,
                  'payment_method': paymentMethod,
                  'inquiry_ref_id': refId,
                },
              );
              if (ctx.mounted) Navigator.pop(ctx);
              final refreshFuture = _loadAll(silent: true);
              if (res['transaction'] is Map<String, dynamic> && mounted) {
                final tx = _PpobTx.fromJson(
                  res['transaction'] as Map<String, dynamic>,
                );
                LocalNotificationService.instance.showPpobSuccess(
                  productName: product.name,
                  target: '$customerName ($target)',
                  amountLabel: formatRupiah(tx.sellingPrice),
                );
                final action = await showPaymentSuccessAnimation(
                  context,
                  amount: tx.sellingPrice,
                  paymentMethod: paymentMethod,
                  invoiceId: tx.orderNumber,
                  title: tx.status.toLowerCase() == 'sukses'
                      ? 'Tagihan Lunas!'
                      : 'Pembayaran Diproses',
                  subtitle: '${product.name} · $customerName',
                  primaryLabel: 'Lihat Struk Tagihan',
                  primaryIcon: Icons.receipt_long_rounded,
                  detailLabel: 'Tutup',
                  showShareWa: false,
                );
                await refreshFuture;
                if (mounted && action == PaymentSuccessAction.print) {
                  _showTxDetailSheet(tx);
                }
              } else {
                await refreshFuture;
              }
            } catch (e) {
              if (ctx.mounted) setSheetState(() => submitting = false);
              if (mounted) {
                showFormValidationAlert(
                  context,
                  e.toString().replaceFirst('Exception: ', ''),
                  'Pembayaran Gagal',
                );
              }
            }
          }

          return _SheetWrap(
            title: 'Konfirmasi Bayar Tagihan',
            subtitle: product.name,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.slate50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      _billInfoRow('Nama Peserta', customerName, bold: true),
                      const SizedBox(height: 6),
                      _billInfoRow('ID / Nomor', target),
                      if (period != null && period.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        _billInfoRow('Periode / Info', period),
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(height: 1, color: AppColors.border),
                      ),
                      _billInfoRow('Tagihan Pokok', formatRupiah(billAmount)),
                      const SizedBox(height: 4),
                      _billInfoRow('Biaya Admin', formatRupiah(adminFee)),
                      const SizedBox(height: 6),
                      _billInfoRow(
                        'Total Modal Toko',
                        formatRupiah(storeCost),
                        bold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setSheetState(() {}),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                    fontFeatures: _tabular,
                  ),
                  decoration: _inputDec(
                    'Harga Jual ke Pelanggan (Rp)',
                    hint: defaultSelling.toStringAsFixed(0),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Estimasi Untung Toko',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.slate500,
                      ),
                    ),
                    Text(
                      formatRupiah(profit),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: profit >= 0 ? AppColors.green : AppColors.danger,
                        fontFeatures: _tabular,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: ['Tunai', 'QRIS', 'Transfer'].map((m) {
                    final active = paymentMethod == m;
                    return ChoiceChip(
                      label: Text(m),
                      selected: active,
                      showCheckmark: false,
                      selectedColor: AppColors.navy,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : AppColors.navy,
                      ),
                      onSelected: (_) =>
                          setSheetState(() => paymentMethod = m),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: submitting ? null : payNow,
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
                            'Bayar Tagihan · ${formatRupiah(sellPrice)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 400), priceCtrl.dispose);
  }

  Widget _billInfoRow(String label, String value, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.slate500),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: AppColors.navy,
              fontFeatures: _tabular,
            ),
          ),
        ),
      ],
    );
  }

  bool get _isGameCategory =>
      _selectedCategory.trim().toLowerCase().contains('game');

  String _resolvedTargetNo() {
    final base = _targetCtrl.text.trim();
    if (_isGameCategory && _zoneCtrl.text.trim().isNotEmpty) {
      return '$base${_zoneCtrl.text.trim()}';
    }
    return base;
  }

  Future<T?> _openSearchablePickerSheet<T>({
    required String title,
    required String subtitle,
    required String searchHint,
    required List<T> items,
    required String Function(T item) labelOf,
    required bool Function(T item) isSelected,
    String? allOptionLabel,
    bool isAllSelected = false,
  }) async {
    final searchCtrl = TextEditingController();
    int renderLimit = 50;
    final sentinelAll = Object();

    final picked = await showModalBottomSheet<Object?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = q.isEmpty
              ? items
              : items
                  .where((item) => labelOf(item).toLowerCase().contains(q))
                  .toList();
          final visible = filtered.take(renderLimit).toList();

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.78,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: AppColors.slate300,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Row(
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
                                    color: AppColors.navy,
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
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: searchCtrl,
                        autofocus: true,
                        onChanged: (_) => setSheetState(() => renderLimit = 50),
                        decoration: InputDecoration(
                          hintText: searchHint,
                          hintStyle: const TextStyle(
                            fontSize: 13,
                            color: AppColors.slate400,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: AppColors.slate500,
                          ),
                          suffixIcon: searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () {
                                    searchCtrl.clear();
                                    setSheetState(() => renderLimit = 50);
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: AppColors.paper,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.border),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                  decoration: const BoxDecoration(
                    color: AppColors.paper,
                    border: Border.symmetric(
                      horizontal: BorderSide(color: AppColors.border),
                    ),
                  ),
                  child: Text(
                    'Menampilkan ${visible.length} dari ${filtered.length} hasil',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate500,
                    ),
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Tidak ditemukan hasil untuk "${searchCtrl.text.trim()}"',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.slate500,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          itemCount: visible.length +
                              (allOptionLabel != null && q.isEmpty ? 1 : 0) +
                              (filtered.length > visible.length ? 1 : 0),
                          itemBuilder: (_, idx) {
                            var offset = 0;
                            if (allOptionLabel != null && q.isEmpty) {
                              if (idx == 0) {
                                return ListTile(
                                  dense: true,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  tileColor: isAllSelected
                                      ? AppColors.orangeSoft
                                      : null,
                                  title: Text(
                                    allOptionLabel,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: isAllSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  trailing: isAllSelected
                                      ? const Icon(
                                          Icons.check_circle_rounded,
                                          size: 18,
                                          color: AppColors.navy,
                                        )
                                      : null,
                                  onTap: () => Navigator.pop(ctx, sentinelAll),
                                );
                              }
                              offset = 1;
                            }

                            final itemIdx = idx - offset;
                            if (itemIdx >= visible.length) {
                              final remaining = filtered.length - visible.length;
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Center(
                                  child: OutlinedButton(
                                    onPressed: () => setSheetState(
                                      () => renderLimit += 50,
                                    ),
                                    child: Text(
                                      'Tampilkan 50 Lainnya (sisa $remaining)',
                                    ),
                                  ),
                                ),
                              );
                            }

                            final item = visible[itemIdx];
                            final selected = isSelected(item);
                            return ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              tileColor:
                                  selected ? AppColors.orangeSoft : null,
                              title: Text(
                                labelOf(item),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: AppColors.ink,
                                ),
                              ),
                              trailing: selected
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: AppColors.navy,
                                    )
                                  : null,
                              onTap: () => Navigator.pop(ctx, item),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 300), searchCtrl.dispose);
    if (picked == null || identical(picked, sentinelAll)) return null;
    return picked as T;
  }

  Future<void> _openPurchaseSheet(_PpobProduct product) async {
    final targetConfig = _targetConfigForCategory(_selectedCategory);
    final rawTarget = _targetCtrl.text.trim();
    final validation = validatePpobTarget(
      category: _selectedCategory,
      rawValue: rawTarget,
      isBpjsKetenagakerjaan: _isBpjsKetenagakerjaan,
    );
    if (!validation.valid) {
      showFormValidationAlert(
        context,
        validation.message.isNotEmpty
            ? validation.message
            : targetConfig.emptyError,
      );
      return;
    }

    final target = _resolvedTargetNo();

    if (product.isBill) {
      await _openBillInquiryAndPaySheet(product, target);
      return;
    }

    if (_walletBalance < product.sellerPrice) {
      _toast(
        'Saldo Dompet PPOB kurang (${formatRupiah(_walletBalance)}). Silakan isi saldo dulu.',
        isError: true,
      );
      _openTopUpSheet();
      return;
    }

    final priceCtrl = TextEditingController(
      text: product.sellingPrice.toStringAsFixed(0),
    );
    String paymentMethod = 'Tunai';
    bool submitting = false;
    bool checkingPlnInSheet = false;
    // Wajib konfirmasi 1-tap jika nama pelanggan belum terverifikasi (mis. Pulsa/Data/E-Money/Games)
    bool targetConfirmed = _plnCustomerName != null;
    final idempotencyKey =
        '${DateTime.now().millisecondsSinceEpoch}-${product.sku}';
    final isPln = targetConfig.showPlnCheck;
    final groupedTarget = formatPpobTargetPreview(
      rawTarget,
      numericOnly: targetConfig.digitsOnly,
    );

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

          Future<void> checkPlnInline() async {
            if (checkingPlnInSheet) return;
            setSheetState(() => checkingPlnInSheet = true);
            await _checkPln();
            if (ctx.mounted) {
              setSheetState(() {
                checkingPlnInSheet = false;
                if (_plnCustomerName != null) targetConfirmed = true;
              });
            }
          }

          Future<void> process() async {
            if (submitting) return;
            if (!targetConfirmed) {
              _toast(
                'Centang konfirmasi nomor tujuan terlebih dahulu.',
                isError: true,
              );
              return;
            }
            if (sellPrice < product.sellerPrice) {
              _toast(
                'Harga jual tidak boleh kurang dari modal (${formatRupiah(product.sellerPrice)}).',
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
                  'idempotency_key': idempotencyKey,
                },
              );
              if (ctx.mounted) Navigator.pop(ctx);
              final refreshFuture = _loadAll(silent: true);
              if (res['transaction'] is Map<String, dynamic> && mounted) {
                final tx = _PpobTx.fromJson(
                  res['transaction'] as Map<String, dynamic>,
                );
                LocalNotificationService.instance.showPpobSuccess(
                  productName: product.name,
                  target: target,
                  amountLabel: formatRupiah(tx.sellingPrice),
                );
                final action = await showPaymentSuccessAnimation(
                  context,
                  amount: tx.sellingPrice,
                  paymentMethod: paymentMethod,
                  invoiceId: tx.orderNumber,
                  title: tx.status.toLowerCase() == 'sukses'
                      ? 'Transaksi Berhasil!'
                      : 'Transaksi Diproses',
                  subtitle: '${product.name} · $target',
                  primaryLabel: 'Lihat Struk & Token',
                  primaryIcon: Icons.receipt_long_rounded,
                  detailLabel: 'Tutup',
                  showShareWa: false,
                );
                await refreshFuture;
                if (mounted && action == PaymentSuccessAction.print) {
                  _showTxDetailSheet(tx);
                }
              } else {
                await refreshFuture;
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
                // Highlight Verifikasi Nomor Tujuan (Anti Salah Ketik)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.navy.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.navy.withValues(alpha: 0.22),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'PERIKSA NOMOR TUJUAN',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: AppColors.slate500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isGameCategory && _zoneCtrl.text.trim().isNotEmpty
                            ? '$groupedTarget (Server: ${_zoneCtrl.text.trim()})'
                            : groupedTarget,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                          letterSpacing: 0.6,
                          fontFeatures: _tabular,
                        ),
                      ),
                      if (_plnCustomerName != null ||
                          validation.detectedOperator != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.green.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            _plnCustomerName != null
                                ? '$_plnCustomerName${_plnPower != null ? ' · $_plnPower' : ''}'
                                : 'Operator ${validation.detectedOperator}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.green,
                            ),
                          ),
                        ),
                      ],
                      if (isPln && _plnCustomerName == null) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed:
                              checkingPlnInSheet ? null : checkPlnInline,
                          icon: checkingPlnInSheet
                              ? const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.bolt_rounded,
                                  size: 16,
                                  color: AppColors.navy,
                                ),
                          label: const Text(
                            'Cek Nama Pelanggan PLN Dulu',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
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
                      _KvRow(
                        'Potong Saldo PPOB',
                        formatRupiah(product.sellerPrice),
                      ),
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
                  'Keuntungan toko: ${formatRupiah(profit.clamp(0, double.infinity))}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: profit >= 0 ? AppColors.green : AppColors.danger,
                    fontFeatures: _tabular,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: ['Tunai', 'QRIS', 'Transfer'].map((m) {
                    final active = paymentMethod == m;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: m == 'Transfer' ? 0 : 8),
                        child: _ChoicePill(
                          label: m,
                          selected: active,
                          onTap: () => setSheetState(() => paymentMethod = m),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setSheetState(
                    () => targetConfirmed = !targetConfirmed,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Checkbox(
                            value: targetConfirmed,
                            activeColor: AppColors.navy,
                            onChanged: (v) => setSheetState(
                              () => targetConfirmed = v ?? false,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Saya sudah memastikan nomor tujuan $groupedTarget benar. Transaksi PPOB sukses tidak dapat dibatalkan.',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF92400E),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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
                    onPressed: (submitting || !targetConfirmed) ? null : process,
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
              tooltip: 'Atur Margin Toko',
              icon: const Icon(Icons.tune_rounded, size: 21),
              onPressed: _openMarginSheet,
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
                              _buildWalletHeroCard(),
                              const SizedBox(height: 16),

                              // ── 3 Clean Segmented Tabs ──────────────────────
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
                                      label: 'Beli',
                                      selected: _tab == 0,
                                      onTap: () => setState(() => _tab = 0),
                                    ),
                                    _TabBtn(
                                      label: 'Riwayat',
                                      selected: _tab == 1,
                                      onTap: () => setState(() => _tab = 1),
                                    ),
                                    _TabBtn(
                                      label: 'Mutasi',
                                      selected: _tab == 2,
                                      onTap: () => setState(() => _tab = 2),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              if (_tab == 0)
                                _buildBuySection(isPln)
                              else if (_tab == 1)
                                _buildHistorySection()
                              else
                                _buildLedgerSection(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildWalletHeroCard() {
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
                'SALDO DOMPET PPOB',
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
                  'Margin +${formatRupiah(_markupAmount)}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.amber,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(_walletBalance),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                fontFeatures: _tabular,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _openTopUpSheet,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.amber,
                    foregroundColor: AppColors.navy,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                  label: const Text(
                    'Isi Saldo',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              if (_canManage) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openMarginSheet,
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
                      'Atur Margin',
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

  bool get _isBpjsCategory =>
      _selectedCategory.trim().toLowerCase().contains('bpjs');

  bool get _isBpjsKetenagakerjaan =>
      _isBpjsCategory &&
      _selectedBrand.trim().toLowerCase().contains('ketenagakerjaan');

  String _resolveBpjsBrand({required bool ketenagakerjaan}) {
    final keyword = ketenagakerjaan ? 'ketenagakerjaan' : 'kesehatan';
    for (final b in _brands) {
      if (b.toLowerCase().contains(keyword)) return b;
    }
    return ketenagakerjaan ? 'BPJS KETENAGAKERJAAN' : 'BPJS KESEHATAN';
  }

  void _selectCategoryFromGrid(String cat) {
    final isBpjs = cat.trim().toLowerCase().contains('bpjs');
    setState(() {
      _selectedCategory = cat;
      _selectedBrand = isBpjs ? 'BPJS KESEHATAN' : 'Semua';
      _selectedBillSku = null;
      _detectedOperator = null;
      _plnCustomerName = null;
      _plnPower = null;
      _targetCtrl.clear();
      _zoneCtrl.clear();
      _showCategoryGrid = false;
    });
    _loadProductsOnly();
  }

  _PpobTargetFieldConfig _targetConfigForCategory(String rawCategory) {
    final key = rawCategory.trim().toLowerCase();
    if (key.contains('pln') || key.contains('listrik')) {
      return const _PpobTargetFieldConfig(
        label: 'Nomor Meter / ID Pelanggan PLN',
        hint: 'Contoh: 32121533296',
        emptyError: 'Masukkan nomor meter / ID Pelanggan PLN terlebih dahulu.',
        keyboardType: TextInputType.number,
        digitsOnly: true,
        detectOperator: false,
        showPlnCheck: true,
        minLength: 6,
      );
    }
    if (key.contains('game')) {
      return const _PpobTargetFieldConfig(
        label: 'User ID / Player ID Game',
        hint: 'Contoh: 12345678(1234)',
        helperText:
            'Masukkan User ID game (+ Server/Zone ID jika diminta oleh game).',
        emptyError: 'Masukkan User ID / Player ID game tujuan terlebih dahulu.',
        keyboardType: TextInputType.text,
        digitsOnly: false,
        detectOperator: false,
        showPlnCheck: false,
        minLength: 4,
      );
    }
    if (key.contains('voucher')) {
      return const _PpobTargetFieldConfig(
        label: 'ID Akun / Tujuan Voucher',
        hint: 'Contoh: User ID game atau 0812xxxxxxxx',
        helperText:
            'Kode voucher / SN akan tampil otomatis di struk setelah transaksi sukses.',
        emptyError: 'Masukkan ID Akun / tujuan voucher terlebih dahulu.',
        keyboardType: TextInputType.text,
        digitsOnly: false,
        detectOperator: false,
        showPlnCheck: false,
        minLength: 4,
      );
    }
    if (key.contains('e-money') ||
        key.contains('emoney') ||
        key.contains('wallet') ||
        key.contains('uang elektronik') ||
        key.contains('toll') ||
        key.contains('tol')) {
      return const _PpobTargetFieldConfig(
        label: 'Nomor HP / Nomor Kartu E-Money',
        hint: 'Contoh: 0812xxxxxxxx / 16 digit kartu',
        emptyError: 'Masukkan nomor HP atau nomor kartu e-money tujuan.',
        keyboardType: TextInputType.number,
        digitsOnly: true,
        detectOperator: false,
        showPlnCheck: false,
        minLength: 6,
      );
    }
    if (key.contains('bpjs')) {
      if (_isBpjsKetenagakerjaan) {
        return const _PpobTargetFieldConfig(
          label: 'NIK / No. KPJ BPJS Ketenagakerjaan',
          hint: 'Contoh: 3317xxxxxxxxxxxx (16 digit NIK)',
          helperText:
              'Masukkan 16 digit NIK atau nomor kepesertaan BPJS Ketenagakerjaan.',
          emptyError:
              'Masukkan NIK / No. KPJ BPJS Ketenagakerjaan terlebih dahulu.',
          keyboardType: TextInputType.number,
          digitsOnly: true,
          detectOperator: false,
          showPlnCheck: false,
          minLength: 8,
        );
      }
      return const _PpobTargetFieldConfig(
        label: 'No. Kartu / VA BPJS Kesehatan',
        hint: 'Contoh: 0001234567890 (13–16 digit)',
        helperText:
            'Masukkan nomor kartu peserta atau nomor Virtual Account BPJS Kesehatan.',
        emptyError: 'Masukkan nomor kartu / VA BPJS Kesehatan terlebih dahulu.',
        keyboardType: TextInputType.number,
        digitsOnly: true,
        detectOperator: false,
        showPlnCheck: false,
        minLength: 8,
      );
    }
    if (key.contains('pdam') ||
        key.contains('internet') ||
        key.contains('tv') ||
        key.contains('pasca') ||
        key.contains('pbb') ||
        key.contains('spt') ||
        key.contains('kredit') ||
        key.contains('angsuran') ||
        key.contains('multifinance') ||
        key.contains('pendidikan')) {
      return const _PpobTargetFieldConfig(
        label: 'ID Pelanggan / Nomor Tagihan',
        hint: 'Masukkan ID pelanggan / nomor kontrak',
        emptyError: 'Masukkan ID Pelanggan / nomor tagihan terlebih dahulu.',
        keyboardType: TextInputType.text,
        digitsOnly: false,
        detectOperator: false,
        showPlnCheck: false,
        minLength: 5,
      );
    }
    return const _PpobTargetFieldConfig(
      label: 'Nomor HP Tujuan',
      hint: '0812xxxxxxxx',
      emptyError: 'Masukkan nomor HP tujuan yang valid terlebih dahulu.',
      keyboardType: TextInputType.phone,
      digitsOnly: true,
      detectOperator: true,
      showPlnCheck: false,
      minLength: 8,
    );
  }

  _PpobCategoryVisual _visualForCategory(String rawCategory) {
    final key = rawCategory.trim().toLowerCase();
    if (key.contains('pulsa')) {
      return const _PpobCategoryVisual(
        label: 'Pulsa',
        icon: Icons.smartphone_rounded,
        assetPath: 'assets/images/ppob/pulsa.png',
        accent: AppColors.green,
      );
    }
    if (key == 'data' || key.contains('paket data')) {
      return const _PpobCategoryVisual(
        label: 'Paket Data',
        icon: Icons.language_rounded,
        assetPath: 'assets/images/ppob/paket-data.png',
        accent: AppColors.green,
      );
    }
    if (key.contains('pln') || key.contains('listrik')) {
      return const _PpobCategoryVisual(
        label: 'Listrik PLN',
        icon: Icons.bolt_rounded,
        assetPath: 'assets/images/ppob/listrik-pln.png',
        accent: AppColors.amber,
      );
    }
    if (key.contains('e-money') ||
        key.contains('emoney') ||
        key.contains('wallet') ||
        key.contains('uang elektronik')) {
      return const _PpobCategoryVisual(
        label: 'Uang Elektronik',
        icon: Icons.account_balance_wallet_outlined,
        assetPath: 'assets/images/ppob/uang-elektronik.png',
        accent: AppColors.green,
      );
    }
    if (key.contains('pdam') || key.contains('air')) {
      return const _PpobCategoryVisual(
        label: 'Air PDAM',
        icon: Icons.water_drop_outlined,
        assetPath: 'assets/images/ppob/air-pdam.png',
        accent: Color(0xFF0EA5E9),
      );
    }
    if (key.contains('bpjs')) {
      return const _PpobCategoryVisual(
        label: 'BPJS',
        icon: Icons.health_and_safety_outlined,
        assetPath: 'assets/images/ppob/bpjs.png',
        accent: AppColors.green,
      );
    }
    if (key.contains('internet') || key.contains('wifi') || key.contains('tv')) {
      return const _PpobCategoryVisual(
        label: 'Internet & TV',
        icon: Icons.router_outlined,
        assetPath: 'assets/images/ppob/internet-tv.png',
        accent: AppColors.green,
      );
    }
    if (key.contains('voucher')) {
      return const _PpobCategoryVisual(
        label: 'Voucher',
        icon: Icons.confirmation_number_outlined,
        assetPath: 'assets/images/ppob/voucher.png',
        accent: AppColors.amber,
      );
    }
    if (key.contains('game')) {
      return const _PpobCategoryVisual(
        label: 'Games',
        icon: Icons.sports_esports_rounded,
        assetPath: 'assets/images/ppob/game.png',
        accent: Color(0xFF6366F1),
      );
    }
    if (key.contains('pasca')) {
      return const _PpobCategoryVisual(
        label: 'Pascabayar',
        icon: Icons.receipt_long_outlined,
        assetPath: 'assets/images/ppob/pascabayar.png',
        accent: AppColors.amber,
      );
    }
    if (key.contains('pbb') || key.contains('pajak')) {
      return const _PpobCategoryVisual(
        label: 'Pajak PBB',
        icon: Icons.home_work_outlined,
        assetPath: 'assets/images/ppob/pajak-pbb.png',
        accent: AppColors.green,
      );
    }
    if (key.contains('spt')) {
      return const _PpobCategoryVisual(
        label: 'Bayar SPT',
        icon: Icons.description_outlined,
        assetPath: 'assets/images/ppob/bayar-spt.png',
        accent: AppColors.amber,
      );
    }
    if (key.contains('kartu kredit') || key.contains('credit')) {
      return const _PpobCategoryVisual(
        label: 'Kartu Kredit',
        icon: Icons.credit_card_outlined,
        assetPath: 'assets/images/ppob/kartu-kredit.png',
        accent: AppColors.green,
      );
    }
    if (key.contains('multifinance') ||
        key.contains('angsuran') ||
        key.contains('kredit')) {
      return const _PpobCategoryVisual(
        label: 'Angsuran Kredit',
        icon: Icons.directions_car_outlined,
        assetPath: 'assets/images/ppob/angsuran-kredit.png',
        accent: AppColors.green,
      );
    }
    if (key.contains('belanja') || key.contains('toko') || key.contains('ecommerce')) {
      return const _PpobCategoryVisual(
        label: 'Belanja & Toko',
        icon: Icons.shopping_bag_outlined,
        assetPath: 'assets/images/ppob/belanja-toko.png',
        accent: AppColors.amber,
      );
    }
    if (key.contains('pendidikan')) {
      return const _PpobCategoryVisual(
        label: 'Pendidikan',
        icon: Icons.school_outlined,
        assetPath: 'assets/images/ppob/pendidikan.png',
        accent: AppColors.green,
      );
    }
    if (key.contains('sms') || key.contains('telp') || key.contains('masa aktif')) {
      return _PpobCategoryVisual(
        label: rawCategory,
        icon: Icons.phone_in_talk_rounded,
        assetPath: null,
        accent: const Color(0xFF0EA5E9),
      );
    }
    if (key.contains('toll') || key.contains('tol')) {
      return const _PpobCategoryVisual(
        label: 'E-Toll',
        icon: Icons.toll_outlined,
        assetPath: 'assets/images/ppob/uang-elektronik.png',
        accent: AppColors.amber,
      );
    }
    return _PpobCategoryVisual(
      label: rawCategory,
      icon: Icons.grid_view_rounded,
      assetPath: 'assets/images/ppob/semua-kategori.png',
      accent: AppColors.navy,
    );
  }

  Widget _buildCategoryGridSection() {
    const maxCollapsed = 11;
    final hasOverflow = !_showAllCategories && _categories.length > maxCollapsed;
    final visibleCategories = hasOverflow
        ? _categories.take(maxCollapsed).toList()
        : _categories;
    final totalTiles = visibleCategories.length + (hasOverflow ? 1 : 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'KATEGORI LAYANAN PPOB',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppColors.navy,
                ),
              ),
            ),
            if (_showAllCategories && _categories.length > maxCollapsed)
              TextButton(
                onPressed: () => setState(() => _showAllCategories = false),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Ringkas',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth < 310 ? 3 : 4;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: totalTiles,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 8,
                mainAxisSpacing: 14,
                mainAxisExtent: 98,
              ),
              itemBuilder: (_, index) {
                if (hasOverflow && index == visibleCategories.length) {
                  return _PpobCategoryTile(
                    label: 'Semua Kategori',
                    icon: Icons.grid_view_rounded,
                    assetPath: 'assets/images/ppob/semua-kategori.png',
                    accent: AppColors.green,
                    onTap: () => setState(() => _showAllCategories = true),
                  );
                }
                final cat = visibleCategories[index];
                final visual = _visualForCategory(cat);
                return _PpobCategoryTile(
                  label: visual.label,
                  icon: visual.icon,
                  assetPath: visual.assetPath,
                  accent: visual.accent,
                  onTap: () => _selectCategoryFromGrid(cat),
                );
              },
            );
          },
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 18,
                  color: Color(0xFFD97706),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: AppColors.ink,
                    ),
                    children: [
                      const TextSpan(
                        text: 'Tips Jualan: ',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(
                        text:
                            'Klik salah satu kategori di atas untuk mulai transaksi. Margin aktif ${formatRupiah(_markupAmount)} per transaksi!',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBuySection(bool isPln) {
    if (_showCategoryGrid) {
      return _buildCategoryGridSection();
    }

    final activeVisual = _visualForCategory(_selectedCategory);
    final targetConfig = _targetConfigForCategory(_selectedCategory);
    final rawTarget = _targetCtrl.text.trim();
    final validation = validatePpobTarget(
      category: _selectedCategory,
      rawValue: rawTarget,
      isBpjsKetenagakerjaan: _isBpjsKetenagakerjaan,
    );

    final billProducts = deduplicatePpobByName<_PpobProduct>(
      _products.where((p) => p.isBill).toList(),
      nameOf: (p) => p.name,
      costOf: (p) => p.sellerPrice,
    );
    final isPostpaidOnly = _isBpjsCategory ||
        (_products.isNotEmpty && _products.every((p) => p.isBill));
    final isBpjsUnavailable = _isBpjsCategory && billProducts.isEmpty;

    _PpobProduct? activeBillProduct;
    if (isPostpaidOnly && billProducts.isNotEmpty) {
      if (_isBpjsCategory || billProducts.length == 1) {
        activeBillProduct = billProducts.first;
      } else if (_selectedBillSku != null) {
        for (final p in billProducts) {
          if (p.sku == _selectedBillSku) {
            activeBillProduct = p;
            break;
          }
        }
      }
    }

    final catLower = _selectedCategory.trim().toLowerCase();
    final isPdamCategory = catLower.contains('pdam') || catLower.contains('air');
    final isInternetCategory = catLower.contains('internet') || catLower.contains('tv');
    final isEmoneyCategory = catLower.contains('e-money') ||
        catLower.contains('emoney') ||
        catLower.contains('uang elektronik') ||
        catLower.contains('wallet');
    final isPhoneOrEmoney = targetConfig.detectOperator || isEmoneyCategory;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header kategori aktif + tombol kembali ke grid 4 kolom
        Row(
          children: [
            Material(
              color: Colors.white,
              shape: const StadiumBorder(
                side: BorderSide(color: AppColors.border),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => setState(() => _showCategoryGrid = true),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.arrow_back_rounded,
                        size: 15,
                        color: AppColors.navy,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Kategori',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            if (activeVisual.assetPath != null)
              Image.asset(
                activeVisual.assetPath!,
                width: 24,
                height: 24,
                fit: BoxFit.contain,
                cacheWidth: 72,
                cacheHeight: 72,
                errorBuilder: (_, __, ___) => Icon(
                  activeVisual.icon,
                  size: 18,
                  color: activeVisual.accent,
                ),
              )
            else
              Icon(activeVisual.icon, size: 20, color: activeVisual.accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                activeVisual.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Segmented selector khusus BPJS Kesehatan vs Ketenagakerjaan (tanpa pilih wilayah)
        if (_isBpjsCategory) ...[
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _BpjsTypeBtn(
                    icon: Icons.health_and_safety_outlined,
                    label: 'BPJS Kesehatan',
                    selected: !_isBpjsKetenagakerjaan,
                    onTap: () {
                      final targetBrand =
                          _resolveBpjsBrand(ketenagakerjaan: false);
                      if (_selectedBrand == targetBrand) return;
                      setState(() {
                        _selectedBrand = targetBrand;
                        _selectedBillSku = null;
                        _targetCtrl.clear();
                      });
                      _loadProductsOnly();
                    },
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _BpjsTypeBtn(
                    icon: Icons.work_outline_rounded,
                    label: 'BPJS Ketenagakerjaan',
                    selected: _isBpjsKetenagakerjaan,
                    onTap: () {
                      final targetBrand =
                          _resolveBpjsBrand(ketenagakerjaan: true);
                      if (_selectedBrand == targetBrand) return;
                      setState(() {
                        _selectedBrand = targetBrand;
                        _selectedBillSku = null;
                        _targetCtrl.clear();
                      });
                      _loadProductsOnly();
                    },
                  ),
                ),
              ],
            ),
          ),
          if (isBpjsUnavailable) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _isBpjsKetenagakerjaan
                          ? 'Layanan BPJS Ketenagakerjaan belum aktif dari penyedia saat ini. Silakan coba lagi nanti atau pilih BPJS Kesehatan.'
                          : 'Layanan BPJS Kesehatan belum aktif dari penyedia saat ini.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF92400E),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],

        // Searchable Picker Button untuk Wilayah PDAM / Provider Pascabayar (siap untuk 200+ wilayah)
        if (!_isBpjsCategory && isPostpaidOnly && billProducts.length > 1) ...[
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final picked = await _openSearchablePickerSheet<_PpobProduct>(
                  title: isPdamCategory
                      ? 'Pilih Wilayah Air PDAM'
                      : isInternetCategory
                          ? 'Pilih Provider Internet / TV'
                          : 'Pilih Layanan ${activeVisual.label}',
                  subtitle:
                      'Ketik nama kota/provider dari ${billProducts.length} layanan tersedia.',
                  searchHint: isPdamCategory
                      ? 'Cari wilayah (mis. Rembang, Jakarta, Bandung)...'
                      : 'Cari nama layanan...',
                  items: billProducts,
                  labelOf: (p) => p.name,
                  isSelected: (p) => p.sku == activeBillProduct?.sku,
                );
                if (picked != null && mounted) {
                  setState(() => _selectedBillSku = picked.sku);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: activeBillProduct != null
                        ? AppColors.navy.withValues(alpha: 0.45)
                        : AppColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: AppColors.slate500,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        activeBillProduct != null
                            ? activeBillProduct.name
                            : isPdamCategory
                                ? 'Cari & pilih wilayah PDAM (${billProducts.length} wilayah)...'
                                : 'Cari & pilih ${activeVisual.label.toLowerCase()} (${billProducts.length} tersedia)...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: activeBillProduct != null
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: activeBillProduct != null
                              ? AppColors.ink
                              : AppColors.slate500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: AppColors.slate500,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Searchable Picker Button untuk Provider / Game / E-Money / Voucher (>1 brand)
        if (!isPostpaidOnly && _brands.length > 1) ...[
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final picked = await _openSearchablePickerSheet<String>(
                  title: _isGameCategory
                      ? 'Pilih Game'
                      : isEmoneyCategory
                          ? 'Pilih Dompet Digital / E-Money'
                          : catLower.contains('voucher')
                              ? 'Pilih Jenis Voucher'
                              : 'Pilih Provider ${activeVisual.label}',
                  subtitle:
                      'Ketik untuk mencari cepat dari ${_brands.length} pilihan.',
                  searchHint: _isGameCategory
                      ? 'Cari game (mis. Mobile Legends, Free Fire)...'
                      : isEmoneyCategory
                          ? 'Cari e-wallet (mis. DANA, OVO, GoPay)...'
                          : 'Cari provider...',
                  items: _brands,
                  labelOf: (b) => b,
                  isSelected: (b) => b == _selectedBrand,
                  allOptionLabel: 'Semua Provider',
                  isAllSelected: _selectedBrand == 'Semua',
                );
                if (!mounted) return;
                final nextBrand = picked ?? 'Semua';
                if (nextBrand != _selectedBrand) {
                  setState(() => _selectedBrand = nextBrand);
                  _loadProductsOnly();
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _selectedBrand != 'Semua'
                        ? AppColors.navy.withValues(alpha: 0.45)
                        : AppColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: AppColors.slate500,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _selectedBrand != 'Semua'
                            ? _selectedBrand
                            : 'Semua Provider (${_brands.length} tersedia) — ketuk untuk pilih',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: _selectedBrand != 'Semua'
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _selectedBrand != 'Semua'
                              ? AppColors.ink
                              : AppColors.slate500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: AppColors.slate500,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Form Input Nomor Tujuan + Validasi Real-Time
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: validation.status == PpobTargetStatus.invalid
                  ? AppColors.danger
                  : validation.status == PpobTargetStatus.valid
                      ? AppColors.green
                      : AppColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _targetCtrl,
                      enabled: !isBpjsUnavailable,
                      keyboardType: targetConfig.keyboardType,
                      inputFormatters: targetConfig.digitsOnly
                          ? [FilteringTextInputFormatter.digitsOnly]
                          : null,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        fontFeatures: _tabular,
                      ),
                      decoration: _inputDec(
                        targetConfig.label,
                        hint: targetConfig.hint,
                      ),
                      onChanged: (v) {
                        // Auto-normalisasi +628 / 628 -> 08 saat tempel nomor dari WhatsApp
                        final normalized = normalizePpobTargetInput(
                          v,
                          digitsOnly: targetConfig.digitsOnly,
                          normalizeIndoPhone: isPhoneOrEmoney,
                          maxLength: 30,
                        );
                        if (normalized != v) {
                          _targetCtrl.value = TextEditingValue(
                            text: normalized,
                            selection: TextSelection.collapsed(
                              offset: normalized.length,
                            ),
                          );
                        }

                        var shouldReload = false;
                        setState(() {
                          if (_plnCustomerName != null) {
                            _plnCustomerName = null;
                            _plnPower = null;
                          }
                          if (targetConfig.detectOperator) {
                            final detected =
                                _detectIndonesianOperator(normalized);
                            if (detected != _detectedOperator) {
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
                                shouldReload = true;
                              }
                            }
                          }
                        });
                        if (shouldReload) _loadProductsOnly();
                      },
                    ),
                  ),
                  if (targetConfig.showPlnCheck) ...[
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
                        onPressed:
                            (_checkingPln || !validation.valid) ? null : _checkPln,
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

              if (_isGameCategory) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _zoneCtrl,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                    fontFeatures: _tabular,
                  ),
                  decoration: _inputDec(
                    'Zone / Server ID (Opsional)',
                    hint: 'Contoh: 2145 (untuk Mobile Legends)',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],

              const SizedBox(height: 8),
              if (validation.status == PpobTargetStatus.valid)
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 15,
                      color: AppColors.green,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        validation.message,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.green,
                        ),
                      ),
                    ),
                  ],
                )
              else if (validation.status == PpobTargetStatus.invalid)
                Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 15,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        validation.message,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                )
              else if (validation.status == PpobTargetStatus.incomplete)
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: Color(0xFFD97706),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        validation.message,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ],
                )
              else if (targetConfig.helperText != null)
                Text(
                  targetConfig.helperText!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.slate500,
                    height: 1.35,
                  ),
                ),

              if (_plnCustomerName != null && isPln) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'PLN Terverifikasi: $_plnCustomerName${_plnPower != null ? ' · $_plnPower' : ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.green,
                    ),
                  ),
                ),
              ],

              // Tombol Cek Tagihan langsung untuk semua kategori Pascabayar (BPJS, PDAM, Internet, dll.)
              if (isPostpaidOnly && !isBpjsUnavailable) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: (activeBillProduct != null && validation.valid)
                        ? () => _openPurchaseSheet(activeBillProduct!)
                        : null,
                    icon: const Icon(Icons.receipt_long_rounded, size: 18),
                    label: Text(
                      activeBillProduct == null
                          ? 'Pilih Wilayah / Layanan Dulu'
                          : 'Cek Tagihan ${activeBillProduct.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Daftar Nominal Produk (HANYA tampil untuk Prabayar/Hybrid SETELAH nomor tujuan valid)
        if (!isPostpaidOnly) ...[
          if (!validation.valid)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Icon(
                    validation.status == PpobTargetStatus.invalid
                        ? Icons.warning_amber_rounded
                        : Icons.dialpad_rounded,
                    size: 32,
                    color: validation.status == PpobTargetStatus.invalid
                        ? AppColors.danger
                        : AppColors.slate400,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    validation.status == PpobTargetStatus.invalid
                        ? 'Periksa kembali format nomor tujuan'
                        : 'Isi ${targetConfig.label} yang valid dulu',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    validation.message.isNotEmpty
                        ? validation.message
                        : 'Daftar nominal ${activeVisual.label} otomatis tampil setelah nomor tujuan valid.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate500,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            )
          else if (_products.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                children: [
                  Icon(Icons.bolt_outlined, size: 34, color: AppColors.slate400),
                  SizedBox(height: 8),
                  Text(
                    'Produk kategori ini belum tersedia',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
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
                                    _products[i].isBill
                                        ? '${_products[i].brand} · Ketuk untuk cek tagihan'
                                        : '${_products[i].brand} · Modal ${formatRupiah(_products[i].sellerPrice)}',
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
                            if (_products[i].isBill)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.navy,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Cek Tagihan',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            else ...[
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
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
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

  Widget _buildLedgerSection() {
    if (_ledgers.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: const Column(
          children: [
            Icon(Icons.account_balance_wallet_outlined,
                size: 32, color: AppColors.slate400),
            SizedBox(height: 8),
            Text(
              'Belum ada mutasi saldo PPOB',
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
          for (var i = 0; i < _ledgers.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: AppColors.border,
              ),
            _buildLedgerRow(_ledgers[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildLedgerRow(_WalletLedger l) {
    final isCredit = l.type == 'topup' || l.type == 'refund';
    final isPending = l.status == 'pending';

    return InkWell(
      onTap: (l.type == 'topup' && isPending)
          ? () => _showTopUpInstructionSheet(l)
          : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.notes ?? l.type.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatDateTime(l.createdAt)} · ${isPending ? 'Menunggu Bayar' : (l.status == 'failed' ? 'Gagal' : 'Saldo ${formatRupiah(l.balanceAfter)}')}',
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
              '${isCredit ? '+' : '-'}${formatRupiah(l.amount)}',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                fontFeatures: _tabular,
                color: isPending
                    ? AppColors.amberDeep
                    : isCredit
                        ? AppColors.green
                        : AppColors.danger,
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

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : AppColors.paper,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.navy : AppColors.border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.ink,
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

class _BpjsTypeBtn extends StatelessWidget {
  const _BpjsTypeBtn({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.navy : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? AppColors.amber : AppColors.slate500,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppColors.slate600,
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

class _PpobTargetFieldConfig {
  const _PpobTargetFieldConfig({
    required this.label,
    required this.hint,
    required this.emptyError,
    required this.keyboardType,
    required this.digitsOnly,
    required this.detectOperator,
    required this.showPlnCheck,
    required this.minLength,
    this.helperText,
  });

  final String label;
  final String hint;
  final String? helperText;
  final String emptyError;
  final TextInputType keyboardType;
  final bool digitsOnly;
  final bool detectOperator;
  final bool showPlnCheck;
  final int minLength;
}

class _PpobCategoryVisual {
  const _PpobCategoryVisual({
    required this.label,
    required this.icon,
    required this.assetPath,
    required this.accent,
  });

  final String label;
  final IconData icon;
  final String? assetPath;
  final Color accent;
}

class _PpobCategoryTile extends StatelessWidget {
  const _PpobCategoryTile({
    required this.label,
    required this.icon,
    required this.assetPath,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final String? assetPath;
  final Color accent;
  final VoidCallback onTap;

  Widget _buildFallbackBadge() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accent.withValues(alpha: 0.28),
        ),
      ),
      child: Icon(icon, size: 26, color: accent),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: Center(
                  child: assetPath != null
                      ? Image.asset(
                          assetPath!,
                          width: 52,
                          height: 52,
                          fit: BoxFit.contain,
                          cacheWidth: 156,
                          cacheHeight: 156,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.medium,
                          semanticLabel: label,
                          errorBuilder: (_, __, ___) => _buildFallbackBadge(),
                        )
                      : _buildFallbackBadge(),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: AppColors.ink,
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
