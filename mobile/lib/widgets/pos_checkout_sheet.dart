import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../screens/receipt_screen.dart';
import '../services/local_notification_service.dart';
import '../services/receipt_pdf_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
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
    _paidCtrl.text = pos.total.round().toString();
    if (_selectedMethod?.isQris == true) {
      _loadQris();
    }
  }

  @override
  void dispose() {
    _paidCtrl.dispose();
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
    if (paid < pos.total) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jumlah uang pembayaran kurang.')),
      );
      return;
    }

    try {
      final trx = await pos.checkout(
        paymentMethodId: _selectedMethod!.id,
        paidAmount: paid,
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
              DropdownButtonFormField<PaymentMethodItem>(
                initialValue: _selectedMethod,
                decoration: const InputDecoration(
                  labelText: 'Metode Pembayaran',
                ),
                items: pos.paymentMethods
                    .map(
                      (pm) => DropdownMenuItem(
                        value: pm,
                        child: Text('${pm.name} (${pm.type})'),
                      ),
                    )
                    .toList(),
                onChanged: (pm) {
                  setState(() {
                    _selectedMethod = pm;
                    _qrisData = null;
                    _qrisError = null;
                  });
                  if (pm?.isQris == true) {
                    _loadQris();
                  }
                },
              ),
              const SizedBox(height: 12),
              if (_selectedMethod?.isQris == true) ...[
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
                decoration: const InputDecoration(
                  labelText: 'Jumlah Uang Diterima (Rp)',
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (_selectedMethod?.isCash == true) ...[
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
              if (paid >= pos.total && pos.total > 0) ...[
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
                    : const Text(
                        'Konfirmasi Bayar',
                        style: TextStyle(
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
