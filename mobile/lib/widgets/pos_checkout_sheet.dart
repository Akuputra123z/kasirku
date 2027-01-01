import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../screens/receipt_screen.dart';
import '../services/api_client.dart';
import '../services/local_notification_service.dart';
import '../services/receipt_pdf_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../utils/form_feedback.dart';
import 'payment_success_overlay.dart';

/// Menampilkan bottom sheet pembayaran terpadu (Tunai / QRIS Dinamis / Transfer)
/// yang dipakai bersama oleh Katalog Kasir dan Pesanan Aktif.
void showPosCheckoutSheet(
  BuildContext context, {
  VoidCallback? onOpenShiftTab,
}) {
  final pos = context.read<PosProvider>();
  if (pos.cart.isEmpty) return;

  if (pos.activeShift == null) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Shift belum dibuka! Silakan buka shift di tab Shift terlebih dahulu.',
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    onOpenShiftTab?.call();
    return;
  }

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _PosCheckoutSheet(),
  );
}

class _PosCheckoutSheet extends StatefulWidget {
  const _PosCheckoutSheet();

  @override
  State<_PosCheckoutSheet> createState() => _PosCheckoutSheetState();
}

class _PosCheckoutSheetState extends State<_PosCheckoutSheet> {
  PaymentMethodItem? _selectedMethod;
  final _paidCtrl = TextEditingController();
  final _kasbonNotesCtrl = TextEditingController();
  final _newCustomerNameCtrl = TextEditingController();
  final _newCustomerPhoneCtrl = TextEditingController();
  bool _isKasbon = false;
  bool _createNewKasbonCustomer = false;
  int? _kasbonCustomerId;
  DateTime? _kasbonDueDate;
  DynamicQrisData? _qrisData;
  bool _qrisLoading = false;
  String? _qrisError;

  @override
  void initState() {
    super.initState();
    final pos = context.read<PosProvider>();
    if (pos.paymentMethods.isNotEmpty) {
      _selectedMethod = pos.paymentMethods.first;
    }
    _kasbonCustomerId = pos.selectedCustomer?.id;
    _createNewKasbonCustomer = pos.customers.isEmpty;
    _paidCtrl.text = pos.total.round().toString();
    if (_selectedMethod?.isQris == true) {
      _loadQris();
    }
  }

  @override
  void dispose() {
    _paidCtrl.dispose();
    _kasbonNotesCtrl.dispose();
    _newCustomerNameCtrl.dispose();
    _newCustomerPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadQris() async {
    final pos = context.read<PosProvider>();
    final amount = pos.total.round();
    if (amount < 1) return;

    _paidCtrl.text = amount.toString();

    if (pos.store?.qrisConfigured != true) {
      setState(() {
        _qrisData = null;
        _qrisError =
            'QRIS statis belum diatur. Buka Pengaturan Toko (ikon profil kanan atas) untuk scan QRIS toko.';
      });
      return;
    }

    setState(() {
      _qrisLoading = true;
      _qrisError = null;
    });

    try {
      final data = await pos.fetchDynamicQris(amount);
      if (!mounted) return;
      setState(() => _qrisData = data);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _qrisData = null;
        _qrisError = e.toString();
      });
    } finally {
      if (mounted) setState(() => _qrisLoading = false);
    }
  }

  void _openQrisZoom() {
    if (_qrisData == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Scan QRIS untuk Membayar',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _qrisData!.merchantName,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slate600,
                ),
              ),
              const SizedBox(height: 16),
              QrImageView(
                data: _qrisData!.payload,
                version: QrVersions.auto,
                size: 250,
                backgroundColor: Colors.white,
              ),
              const SizedBox(height: 16),
              Text(
                formatRupiah(_qrisData!.amount),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Nominal sudah terisi otomatis di QR.',
                style: TextStyle(fontSize: 12, color: AppColors.slate500),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmCheckout() async {
    final pos = context.read<PosProvider>();
    if (_selectedMethod == null) return;

    final paid = double.tryParse(_paidCtrl.text.replaceAll('.', '')) ?? 0;
    int? resolvedCustomerId;
    if (_isKasbon) {
      if (_createNewKasbonCustomer) {
        final name = _newCustomerNameCtrl.text.trim();
        if (name.length < 2) {
          showFormValidationAlert(
            context,
            'Masukkan nama pelanggan minimal 2 karakter.',
          );
          return;
        }
        try {
          final created = await context.read<AuthProvider>().api.post(
            '/customers',
            data: {
              'name': name,
              if (_newCustomerPhoneCtrl.text.trim().isNotEmpty)
                'phone': _newCustomerPhoneCtrl.text.trim(),
            },
          );
          final customerMap = created['customer'] as Map<String, dynamic>?;
          resolvedCustomerId = (customerMap?['id'] as num?)?.toInt();
        } catch (e) {
          if (!mounted) return;
          final msg = (e is ApiException && e.isNetworkError)
              ? 'Tambah pelanggan baru butuh internet. Pilih Pelanggan Lama atau bayar Tunai untuk transaksi offline.'
              : e.toString().replaceFirst('Exception: ', '');
          showFormValidationAlert(context, msg, 'Tidak Dapat Menyimpan');
          return;
        }
      } else {
        resolvedCustomerId = _kasbonCustomerId ?? pos.selectedCustomer?.id;
      }

      if (resolvedCustomerId == null) {
        if (!mounted) return;
        showFormValidationAlert(
          context,
          'Pilih atau buat pelanggan terlebih dahulu untuk Kasbon.',
        );
        return;
      }
    } else if (paid < pos.total) {
      showFormValidationAlert(
        context,
        'Jumlah uang pembayaran masih kurang dari total belanja.',
        'Pembayaran Kurang',
      );
      return;
    }

    String? dueDateStr;
    if (_isKasbon && _kasbonDueDate != null) {
      final d = _kasbonDueDate!;
      dueDateStr =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }

    try {
      final trx = await pos.checkout(
        paymentMethodId: _selectedMethod!.id,
        paidAmount: paid,
        isKasbon: _isKasbon,
        overrideCustomerId: _isKasbon ? resolvedCustomerId : null,
        dueDate: dueDateStr,
        kasbonNotes: _isKasbon ? _kasbonNotesCtrl.text : null,
      );
      if (!mounted) return;
      LocalNotificationService.instance.showTransactionSuccess(
        amountLabel: formatRupiah(trx.totalAmount),
        paymentMethod: trx.paymentMethodName,
        invoiceCode: trx.transactionCode,
      );
      for (final p in pos.products) {
        if (p.stock <= 5) {
          LocalNotificationService.instance.showLowStockAlert(
            productId: p.id,
            productName: p.name,
            remainingStock: p.stock,
          );
          break;
        }
      }
      final store = pos.store ?? context.read<AuthProvider>().store;
      final navigator = Navigator.of(context);
      final hostContext = navigator.context;
      navigator.pop();
      PaymentSuccessAction? action;
      if (hostContext.mounted) {
        action = await showPaymentSuccessAnimation(
          hostContext,
          amount: trx.totalAmount,
          paymentMethod: trx.paymentMethodName,
          changeAmount: trx.changeAmount,
          invoiceId: trx.transactionCode,
          title: _isKasbon ? 'Kasbon Berhasil Dicatat!' : 'Transaksi Berhasil!',
          subtitle: _isKasbon
              ? 'Piutang pelanggan otomatis tercatat di Home'
              : 'Pembayaran telah sukses diterima',
          onShareWa: () => ReceiptPdfService.shareReceiptPdf(
            transaction: trx,
            store: store,
          ),
        );
      }
      if (!hostContext.mounted) return;
      if (action == PaymentSuccessAction.print ||
          action == PaymentSuccessAction.detail) {
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => ReceiptScreen(
              store: store,
              transaction: trx,
              isNewCheckout: true,
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosProvider>();
    final paid = double.tryParse(_paidCtrl.text) ?? 0;
    final change = (paid - pos.total).clamp(0, double.infinity);

    // Deduplikasi item dropdown & pastikan nilai terpilih selalu valid (anti assertion crash)
    final uniqueMethods = <PaymentMethodItem>[];
    final seenMethodIds = <int>{};
    for (final pm in pos.paymentMethods) {
      if (seenMethodIds.add(pm.id)) uniqueMethods.add(pm);
    }
    final activeMethod = uniqueMethods.isEmpty
        ? null
        : uniqueMethods.firstWhere(
            (pm) => pm.id == _selectedMethod?.id,
            orElse: () => uniqueMethods.first,
          );
    if (activeMethod != null && _selectedMethod?.id != activeMethod.id) {
      _selectedMethod = activeMethod;
    }

    final uniqueVouchers = <VoucherItem>[];
    final seenVoucherIds = <int>{};
    for (final v in pos.vouchers) {
      if (seenVoucherIds.add(v.id)) uniqueVouchers.add(v);
    }
    final validVoucherId = pos.selectedVoucher != null &&
            seenVoucherIds.contains(pos.selectedVoucher!.id)
        ? pos.selectedVoucher!.id
        : null;

    final uniqueCustomers = <CustomerItem>[];
    final seenCustomerIds = <int>{};
    for (final c in pos.customers) {
      if (seenCustomerIds.add(c.id)) uniqueCustomers.add(c);
    }
    final validKasbonCustomerId = _kasbonCustomerId != null &&
            seenCustomerIds.contains(_kasbonCustomerId)
        ? _kasbonCustomerId
        : (uniqueCustomers.isNotEmpty ? uniqueCustomers.first.id : null);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pembayaran Kasir',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  Text(
                    '#${pos.activeOrderCode}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.slate50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Subtotal (${pos.totalItems} item)',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.slate500,
                          ),
                        ),
                        Text(
                          formatRupiah(pos.subtotal),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.navy,
                          ),
                        ),
                      ],
                    ),
                    if (pos.discount > 0) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            pos.transactionDiscountEnabled
                                ? 'Diskon Transaksi'
                                : pos.memberPromoActive
                                    ? 'Diskon Member (15%)'
                                    : 'Diskon',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.green,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '-${formatRupiah(pos.discount)}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.green,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (pos.extraFeesTotal > 0) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Biaya Tambahan',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.slate600,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '+${formatRupiah(pos.extraFeesTotal)}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.navy,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (pos.voucherDiscount > 0 &&
                        pos.selectedVoucher != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'Voucher (${pos.selectedVoucher!.code})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.green,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '-${formatRupiah(pos.voucherDiscount)}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.green,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1, color: AppColors.border),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'TOTAL TAGIHAN',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                        Text(
                          formatRupiah(pos.total),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: AppColors.orange,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (uniqueVouchers.isNotEmpty) ...[
                DropdownButtonFormField<int?>(
                  key: ValueKey('voucher_${validVoucherId ?? 0}'),
                  isExpanded: true,
                  initialValue: validVoucherId,
                  decoration: const InputDecoration(
                    labelText: 'Pakai Promo / Voucher (Opsional)',
                    prefixIcon: Icon(
                      Icons.local_offer_outlined,
                      size: 18,
                      color: AppColors.navy,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text(
                        'Tanpa Voucher',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...uniqueVouchers.map((v) {
                      final discLabel = v.isPercentage
                          ? '${v.value.toStringAsFixed(0)}%'
                          : formatRupiah(v.value);
                      final minLabel = v.minOrderAmount > 0
                          ? ' · Min ${formatRupiah(v.minOrderAmount)}'
                          : '';
                      return DropdownMenuItem<int?>(
                        value: v.id,
                        child: Text(
                          '${v.code} — ${v.name} ($discLabel$minLabel)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: (voucherId) {
                    if (voucherId == null) {
                      pos.selectVoucher(null);
                    } else {
                      final picked = uniqueVouchers.firstWhere(
                        (v) => v.id == voucherId,
                      );
                      final err = pos.selectVoucher(picked);
                      if (err != null) {
                        showFormValidationAlert(
                          context,
                          err,
                          'Voucher Belum Memenuhi Syarat',
                        );
                        return;
                      }
                    }
                    setState(() {
                      if (!_isKasbon) {
                        _paidCtrl.text = pos.total.round().toString();
                      }
                      _qrisData = null;
                      _qrisError = null;
                    });
                    if (!_isKasbon && activeMethod?.isQris == true) {
                      _loadQris();
                    }
                  },
                ),
                const SizedBox(height: 12),
              ],
              if (uniqueMethods.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.orangeSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.orangeBorder),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Metode pembayaran belum termuat. Ketuk Muat Ulang.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => pos.loadBootstrap(),
                        child: const Text('Muat Ulang'),
                      ),
                    ],
                  ),
                )
              else
                DropdownButtonFormField<int>(
                  key: ValueKey('pm_${activeMethod?.id ?? 0}'),
                  isExpanded: true,
                  initialValue: activeMethod?.id,
                  decoration: const InputDecoration(
                    labelText: 'Metode Pembayaran',
                  ),
                  items: uniqueMethods
                      .map(
                        (pm) => DropdownMenuItem<int>(
                          value: pm.id,
                          child: Text(
                            '${pm.name} (${pm.type})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (pmId) {
                    if (pmId == null) return;
                    final pm = uniqueMethods.firstWhere((e) => e.id == pmId);
                    setState(() {
                      _selectedMethod = pm;
                      _qrisData = null;
                      _qrisError = null;
                    });
                    if (pm.isQris) {
                      _loadQris();
                    }
                  },
                ),
              const SizedBox(height: 12),
              // Toggle & Form Lengkap Kasbon (Bayar Nanti)
              Container(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                decoration: BoxDecoration(
                  color: _isKasbon ? AppColors.orangeSoft : AppColors.slate50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _isKasbon ? AppColors.orangeBorder : AppColors.border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: AppColors.navy,
                      title: const Text(
                        'Catat sebagai Kasbon (Bayar Nanti)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      subtitle: Text(
                        _isKasbon
                            ? 'Sisa tagihan otomatis masuk Buku Kasbon pelanggan'
                            : 'Aktifkan jika pelanggan bayar nanti / DP sebagian',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.slate500,
                        ),
                      ),
                      value: _isKasbon,
                      onChanged: (v) {
                        setState(() {
                          _isKasbon = v;
                          if (v) {
                            _paidCtrl.text = '0';
                            _kasbonCustomerId ??= pos.selectedCustomer?.id ??
                                (pos.customers.isNotEmpty
                                    ? pos.customers.first.id
                                    : null);
                            if (pos.customers.isEmpty) {
                              _createNewKasbonCustomer = true;
                            }
                          } else {
                            _paidCtrl.text = pos.total.round().toString();
                          }
                        });
                      },
                    ),
                    if (_isKasbon) ...[
                      const Divider(height: 12, color: AppColors.orangeBorder),
                      // Switcher: Pelanggan Terdaftar vs Tambah Baru
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          ChoiceChip(
                            label: const Text('Pelanggan Lama'),
                            selected: !_createNewKasbonCustomer,
                            showCheckmark: false,
                            selectedColor: AppColors.navy,
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: !_createNewKasbonCustomer
                                  ? Colors.white
                                  : AppColors.navy,
                            ),
                            onSelected: pos.customers.isEmpty
                                ? null
                                : (_) => setState(
                                      () => _createNewKasbonCustomer = false,
                                    ),
                          ),
                          ChoiceChip(
                            label: const Text('+ Pelanggan Baru'),
                            selected: _createNewKasbonCustomer,
                            showCheckmark: false,
                            selectedColor: AppColors.navy,
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _createNewKasbonCustomer
                                  ? Colors.white
                                  : AppColors.navy,
                            ),
                            onSelected: (_) => setState(
                              () => _createNewKasbonCustomer = true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (!_createNewKasbonCustomer && uniqueCustomers.isNotEmpty)
                        DropdownButtonFormField<int>(
                          key: ValueKey('kasbon_cust_${validKasbonCustomerId ?? 0}'),
                          isExpanded: true,
                          initialValue: validKasbonCustomerId,
                          decoration: const InputDecoration(
                            labelText: 'Pilih Pelanggan Kasbon *',
                            fillColor: Colors.white,
                            filled: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                          selectedItemBuilder: (context) => uniqueCustomers
                              .map(
                                (c) => Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    c.phone != null && c.phone!.isNotEmpty
                                        ? '${c.name} (${c.phone})'
                                        : c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          items: uniqueCustomers
                              .map(
                                (c) => DropdownMenuItem<int>(
                                  value: c.id,
                                  child: Text(
                                    c.phone != null && c.phone!.isNotEmpty
                                        ? '${c.name} (${c.phone})'
                                        : c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _kasbonCustomerId = v),
                        )
                      else ...[
                        TextField(
                          controller: _newCustomerNameCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Nama Pelanggan *',
                            hintText: 'Contoh: Pak Budi',
                            fillColor: Colors.white,
                            filled: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _newCustomerPhoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'No. WhatsApp / HP (Opsional)',
                            hintText: '0812xxxxxxxx',
                            fillColor: Colors.white,
                            filled: true,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      // Jatuh Tempo Cepat
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'Jatuh Tempo (Opsional)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                          if (_kasbonDueDate != null)
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _kasbonDueDate = null),
                              child: Text(
                                '${_kasbonDueDate!.day}/${_kasbonDueDate!.month}/${_kasbonDueDate!.year} ✕',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final days in [3, 7, 14])
                            ActionChip(
                              visualDensity: VisualDensity.compact,
                              label: Text('+$days hari'),
                              backgroundColor: Colors.white,
                              onPressed: () => setState(
                                () => _kasbonDueDate =
                                    DateTime.now().add(Duration(days: days)),
                              ),
                            ),
                          ActionChip(
                            visualDensity: VisualDensity.compact,
                            avatar: const Icon(
                              Icons.calendar_today_rounded,
                              size: 13,
                            ),
                            label: const Text('Pilih'),
                            backgroundColor: Colors.white,
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _kasbonDueDate ??
                                    DateTime.now().add(const Duration(days: 7)),
                                firstDate: DateTime.now(),
                                lastDate:
                                    DateTime.now().add(const Duration(days: 365)),
                              );
                              if (picked != null && mounted) {
                                setState(() => _kasbonDueDate = picked);
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _kasbonNotesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Catatan Kasbon (Opsional)',
                          hintText: 'Contoh: Bayar akhir minggu',
                          fillColor: Colors.white,
                          filled: true,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (!_isKasbon && _selectedMethod?.isQris == true) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.greenSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.green.withValues(alpha: 0.25),
                    ),
                  ),
                  child: _qrisLoading
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.green,
                            ),
                          ),
                        )
                      : _qrisData != null
                          ? Column(
                              children: [
                                Text(
                                  _qrisData!.merchantName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.green,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: QrImageView(
                                    data: _qrisData!.payload,
                                    version: QrVersions.auto,
                                    size: 180,
                                    backgroundColor: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  formatRupiah(_qrisData!.amount),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.green,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Pastikan notifikasi dana masuk diterima sebelum Konfirmasi Bayar.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.slate600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _openQrisZoom,
                                  icon: const Icon(Icons.fullscreen, size: 18),
                                  label: const Text('Perbesar QR'),
                                ),
                              ],
                            )
                          : Text(
                              _qrisError ?? 'QRIS belum tersedia.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.orange,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _paidCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _isKasbon
                      ? 'DP / Bayar Awal (Opsional, Rp)'
                      : 'Jumlah Uang Diterima (Rp)',
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (!_isKasbon && _selectedMethod?.isCash == true) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: const Text('Uang Pas'),
                      onPressed: () => setState(
                        () => _paidCtrl.text = pos.total.round().toString(),
                      ),
                    ),
                    ActionChip(
                      label: const Text('Rp 50.000'),
                      onPressed: () =>
                          setState(() => _paidCtrl.text = '50000'),
                    ),
                    ActionChip(
                      label: const Text('Rp 100.000'),
                      onPressed: () =>
                          setState(() => _paidCtrl.text = '100000'),
                    ),
                  ],
                ),
              ],
              if (_isKasbon) ...[
                const SizedBox(height: 8),
                Text(
                  'Sisa Kasbon: ${formatRupiah((pos.total - paid).clamp(0, double.infinity))}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.danger,
                  ),
                ),
              ] else if (paid >= pos.total && pos.total > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Kembalian: ${formatRupiah(change)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.green,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: pos.submitting ? null : _confirmCheckout,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: pos.submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _isKasbon ? 'Simpan Kasbon' : 'Konfirmasi Bayar',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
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
