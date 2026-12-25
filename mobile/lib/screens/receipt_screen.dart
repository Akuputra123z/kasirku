import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../services/receipt_pdf_service.dart';
import '../services/receipt_printer_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';

class ReceiptScreen extends StatefulWidget {
  final StoreInfo? store;
  final TransactionItem transaction;
  final bool isNewCheckout;

  const ReceiptScreen({
    super.key,
    required this.store,
    required this.transaction,
    this.isNewCheckout = false,
  });

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  final _printer = ReceiptPrinterService();
  String? _savedPrinterName;
  bool _printing = false;
  bool _sharingPdf = false;
  late bool _isVoided =
      const {'cancelled', 'voided'}
          .contains(widget.transaction.status.toLowerCase());
  String? _voidReason;
  String? _toastMessage;
  bool _toastError = false;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _loadPrinterStatus();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadPrinterStatus() async {
    final name = await _printer.getSavedPrinterName();
    if (mounted) {
      setState(() => _savedPrinterName = name);
    }
  }

  void _showPillToast(String message, {bool isError = false}) {
    _toastTimer?.cancel();
    setState(() {
      _toastMessage = message;
      _toastError = isError;
    });
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _toastMessage = null);
    });
  }

  Future<void> _selectPrinterInline() async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      final devices = await _printer.getPairedPrinters();
      if (!mounted) return;
      setState(() => _printing = false);

      if (devices.isEmpty) {
        _showPillToast(
          'Tidak ada printer Bluetooth ter-pair. Pair printer di Pengaturan HP.',
          isError: true,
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
              const SizedBox(height: 8),
              ...devices.map(
                (d) => ListTile(
                  leading: const Icon(Icons.print),
                  title: Text(d.name.isNotEmpty ? d.name : 'Printer Bluetooth'),
                  subtitle: Text(d.macAdress),
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (!mounted) return;
                    setState(() => _printing = true);
                    try {
                      final ok = await _printer.connectAndSave(d);
                      if (!mounted) return;
                      if (ok) {
                        setState(() => _savedPrinterName = d.name);
                        _showPillToast('Terhubung ke ${d.name}');
                      } else {
                        _showPillToast(
                          'Gagal terhubung ke ${d.name}. Pastikan printer menyala.',
                          isError: true,
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        _showPillToast(e.toString(), isError: true);
                      }
                    } finally {
                      if (mounted) setState(() => _printing = false);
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
      setState(() => _printing = false);
      _showPillToast(e.toString(), isError: true);
    }
  }

  Future<void> _handlePrint() async {
    if (widget.store == null || _printing) return;

    setState(() => _printing = true);
    _showPillToast('Mengirim perintah cetak ke printer...');

    try {
      await _printer.printReceipt(
        store: widget.store!,
        transaction: widget.transaction,
      );
      if (mounted) {
        _showPillToast('Struk berhasil dikirim ke printer!');
      }
    } catch (e) {
      if (mounted) {
        _showPillToast(
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _handleShareWhatsApp() async {
    if (_sharingPdf) return;
    setState(() => _sharingPdf = true);
    try {
      await ReceiptPdfService.shareReceiptPdf(
        transaction: widget.transaction,
        store: widget.store,
      );
    } catch (_) {
      final text = _buildWhatsAppReceiptText();
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        _showPillToast('PDF gagal dibuat. Teks struk disalin ke clipboard.');
      }
    } finally {
      if (mounted) setState(() => _sharingPdf = false);
    }
  }

  Future<void> _openVoidSheet() async {
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    bool hasPin = false;
    try {
      final res =
          await context.read<AuthProvider>().api.get('/store/owner-pin');
      hasPin = res['has_pin'] == true;
    } catch (_) {}

    if (!mounted) {
      reasonCtrl.dispose();
      pinCtrl.dispose();
      return;
    }

    bool submitting = false;
    String? errorMsg;

    final voided = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              22,
              4,
              22,
              MediaQuery.of(ctx).viewInsets.bottom + 22,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Batalkan / Retur Transaksi',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.danger,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Stok barang akan otomatis dikembalikan dan transaksi ${widget.transaction.transactionCode} dicatat sebagai Void.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.slate500,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: reasonCtrl,
                  enabled: !submitting,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Alasan Pembatalan *',
                    hintText: 'Contoh: Pembeli batal / salah input item',
                  ),
                ),
                if (hasPin) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: pinCtrl,
                    enabled: !submitting,
                    obscureText: true,
                    maxLength: 6,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      counterText: '',
                      labelText: 'PIN Owner (6 digit) *',
                      hintText: '••••••',
                      prefixIcon: Icon(Icons.pin_outlined, size: 20),
                    ),
                  ),
                ],
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: submitting
                        ? null
                        : () async {
                            final reason = reasonCtrl.text.trim();
                            final pin = pinCtrl.text.trim();
                            if (reason.length < 3) {
                              setSheetState(
                                () => errorMsg = 'Isi alasan minimal 3 huruf.',
                              );
                              return;
                            }
                            if (hasPin && pin.length != 6) {
                              setSheetState(
                                () => errorMsg = 'Masukkan 6 digit PIN Owner.',
                              );
                              return;
                            }
                            setSheetState(() {
                              submitting = true;
                              errorMsg = null;
                            });
                            try {
                              await context.read<AuthProvider>().api.post(
                                '/transactions/${widget.transaction.id}/void',
                                data: {
                                  'reason': reason,
                                  if (pin.isNotEmpty) 'owner_pin': pin,
                                },
                              );
                              if (ctx.mounted) Navigator.of(ctx).pop(reason);
                            } catch (e) {
                              setSheetState(() {
                                submitting = false;
                                errorMsg =
                                    e.toString().replaceFirst('Exception: ', '');
                              });
                            }
                          },
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Konfirmasi Batalkan Transaksi',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 400), () {
      reasonCtrl.dispose();
      pinCtrl.dispose();
    });

    if (voided != null && mounted) {
      setState(() {
        _isVoided = true;
        _voidReason = voided;
      });
      context.read<PosProvider>().syncFromServer();
      _showPillToast('Transaksi dibatalkan & stok dikembalikan.');
    }
  }

  String _buildWhatsAppReceiptText() {
    final trx = widget.transaction;
    final store = widget.store;
    final buf = StringBuffer()
      ..writeln('*${store?.name ?? AppColors.brandName}*')
      ..writeln(
        store?.address.isNotEmpty == true ? store!.address : 'Struk Digital',
      )
      ..writeln('────────────────────')
      ..writeln('No     : #${trx.transactionCode}')
      ..writeln('Waktu  : ${formatDateTime(trx.createdAt)}')
      ..writeln('Kasir  : ${trx.cashierName}')
      ..writeln('Bayar  : ${trx.paymentMethodName}')
      ..writeln('────────────────────');

    for (final item in trx.items) {
      final name = item.variantName != null && item.variantName!.isNotEmpty
          ? '${item.productName} (${item.variantName})'
          : item.productName;
      buf.writeln(
        '• $name\n  ${item.quantity} × ${formatRupiah(item.price)} = ${formatRupiah(item.subtotal)}',
      );
    }

    buf
      ..writeln('────────────────────')
      ..writeln('Subtotal : ${formatRupiah(trx.subtotalAmount)}');
    if (trx.discountAmount > 0) {
      buf.writeln('Diskon   : -${formatRupiah(trx.discountAmount)}');
    }
    if (trx.taxAmount > 0) {
      buf.writeln('Pajak    : ${formatRupiah(trx.taxAmount)}');
    }
    buf
      ..writeln('*TOTAL   : ${formatRupiah(trx.totalAmount)}*')
      ..writeln('Dibayar  : ${formatRupiah(trx.paidAmount)}');
    if (trx.changeAmount > 0) {
      buf.writeln('Kembali  : ${formatRupiah(trx.changeAmount)}');
    }
    buf
      ..writeln('────────────────────')
      ..writeln(store?.receiptFooter ?? 'TERIMA KASIH');

    return buf.toString().trim();
  }

  String _spacedBarcodeLabel(String code) {
    final cleaned = code.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final chunks = <String>[];
    for (var i = 0; i < cleaned.length; i += 4) {
      final end = (i + 4 < cleaned.length) ? i + 4 : cleaned.length;
      chunks.add(cleaned.substring(i, end));
    }
    return chunks.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final trx = widget.transaction;
    final store = widget.store;
    final totalQty = trx.items.fold<int>(0, (s, i) => s + i.quantity);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(57),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 56,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Kembali',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: AppColors.navy,
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Detail Transaksi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                    if (!_isVoided)
                      PopupMenuButton<String>(
                        tooltip: 'Opsi Transaksi',
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: AppColors.navy,
                        ),
                        onSelected: (value) {
                          if (value == 'void') _openVoidSheet();
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem<String>(
                            value: 'void',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.cancel_outlined,
                                  size: 18,
                                  color: AppColors.danger,
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Batalkan / Retur (Void)',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.danger,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    else
                      const SizedBox(width: 48),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_isVoided) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.danger.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.cancel_rounded,
                                color: AppColors.danger,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'TRANSAKSI DIBATALKAN (VOID)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.danger,
                                      ),
                                    ),
                                    if (_voidReason != null &&
                                        _voidReason!.isNotEmpty)
                                      Text(
                                        'Alasan: $_voidReason',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.slate600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      _SuccessHeader(
                        transactionCode: trx.transactionCode,
                        createdAt: trx.createdAt,
                      ),
                      const SizedBox(height: 26),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.border),
                        ),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Store Header
                            Container(
                              padding: const EdgeInsets.only(bottom: 16),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: AppColors.border),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (store?.logoUrl != null &&
                                      store!.logoUrl!.isNotEmpty) ...[
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AppColors.paper,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: CachedNetworkImage(
                                        imageUrl: store.logoUrl!,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, __, ___) =>
                                            const Icon(
                                              Icons.storefront_outlined,
                                              size: 20,
                                              color: AppColors.slate400,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          store?.name ?? AppColors.brandName,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.navy,
                                          ),
                                        ),
                                        if (store != null &&
                                            (store.address.isNotEmpty ||
                                                store.phone.isNotEmpty)) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            [
                                              if (store.address.isNotEmpty)
                                                store.address,
                                              if (store.phone.isNotEmpty)
                                                store.phone,
                                            ].join(' • '),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.slate500,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Cashier & Customer Row
                            Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: AppColors.border),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _MetaColumn(
                                      label: 'KASIR',
                                      value: trx.cashierName,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: _MetaColumn(
                                      label: 'PELANGGAN',
                                      value: trx.customerName?.isNotEmpty ==
                                              true
                                          ? trx.customerName!
                                          : 'Pelanggan Umum',
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Itemized List
                            Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: AppColors.border),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'ITEM BELANJA ($totalQty)',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.7,
                                      color: AppColors.slate500,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  ...trx.items.map(
                                    (item) => Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.variantName != null &&
                                                          item.variantName!
                                                              .isNotEmpty
                                                      ? '${item.productName} (${item.variantName})'
                                                      : item.productName,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.navy,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${item.quantity} × ${formatRupiah(item.price)}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.slate500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            formatRupiah(item.subtotal),
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.navy,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Totals Breakdown
                            Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: AppColors.border),
                                ),
                              ),
                              child: Column(
                                children: [
                                  _BreakdownRow(
                                    label: 'Subtotal Belanja',
                                    value: formatRupiah(trx.subtotalAmount),
                                  ),
                                  if (trx.discountAmount > 0) ...[
                                    const SizedBox(height: 8),
                                    _BreakdownRow(
                                      label: 'Diskon',
                                      value:
                                          '-${formatRupiah(trx.discountAmount)}',
                                      accentColor: AppColors.green,
                                      boldValue: true,
                                    ),
                                  ],
                                  if (trx.taxAmount > 0) ...[
                                    const SizedBox(height: 8),
                                    _BreakdownRow(
                                      label: 'Pajak',
                                      value: formatRupiah(trx.taxAmount),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  _BreakdownRow(
                                    label: 'Dibayar',
                                    value: formatRupiah(trx.paidAmount),
                                  ),
                                  if (trx.changeAmount > 0) ...[
                                    const SizedBox(height: 8),
                                    _BreakdownRow(
                                      label: 'Kembalian',
                                      value: formatRupiah(trx.changeAmount),
                                      accentColor: AppColors.green,
                                      boldValue: true,
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.only(top: 12),
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        top: BorderSide(
                                          color: AppColors.border,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'TOTAL LUNAS',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: 0.7,
                                                color: AppColors.slate500,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              formatRupiah(trx.totalAmount),
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.navy,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              trx.paymentMethodName,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.navy,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Reff: ${trx.transactionCode}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.slate500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Crisp Barcode
                            Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: Column(
                                children: [
                                  SizedBox(
                                    height: 32,
                                    width: 180,
                                    child: CustomPaint(
                                      painter: _ReceiptBarcodePainter(
                                        trx.transactionCode,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _spacedBarcodeLabel(trx.transactionCode),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      letterSpacing: 2.2,
                                      fontFamily: 'monospace',
                                      color: AppColors.slate500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Live Bluetooth Printer Status
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _printing ? null : _selectPrinterInline,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _savedPrinterName != null
                                        ? AppColors.green
                                        : AppColors.slate300,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _savedPrinterName != null
                                        ? 'Printer Siap ($_savedPrinterName) • Ganti'
                                        : 'Printer Belum Terhubung • Ketuk Pilih',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.slate500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _printing ? null : _handlePrint,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.navy,
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                  horizontal: 12,
                                ),
                              ),
                              icon: _printing
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.navy,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.print_outlined,
                                      size: 18,
                                    ),
                              label: const Text(
                                'Cetak Struk',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed:
                                  _sharingPdf ? null : _handleShareWhatsApp,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.navy,
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                  horizontal: 12,
                                ),
                              ),
                              icon: _sharingPdf
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.navy,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.picture_as_pdf_outlined,
                                      size: 18,
                                    ),
                              label: Text(
                                _sharingPdf ? 'Membuat PDF...' : 'Kirim WA',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.orange,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          widget.isNewCheckout
                              ? 'Transaksi Baru'
                              : 'Kembali ke Riwayat',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Micro-Feedback Floating Pill Toast
            Positioned(
              left: 20,
              right: 20,
              bottom: 24,
              child: IgnorePointer(
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  offset: _toastMessage != null
                      ? Offset.zero
                      : const Offset(0, 1.8),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _toastMessage != null ? 1 : 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: _toastError ? AppColors.danger : AppColors.navy,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x28131B2E),
                              blurRadius: 16,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _toastError
                                  ? Icons.error_outline_rounded
                                  : Icons.check_circle_rounded,
                              size: 18,
                              color: _toastError
                                  ? Colors.white
                                  : const Color(0xFF62DF7D),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _toastMessage ?? '',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SuccessHeader extends StatelessWidget {
  final String transactionCode;
  final String? createdAt;

  const _SuccessHeader({
    required this.transactionCode,
    this.createdAt,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(
            color: AppColors.greenSoft,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.check_circle_rounded,
            size: 32,
            color: AppColors.green,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Transaksi Berhasil',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '#$transactionCode • ${formatDateTime(createdAt)}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.slate500,
          ),
        ),
      ],
    );
  }
}

class _MetaColumn extends StatelessWidget {
  final String label;
  final String value;

  const _MetaColumn({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.7,
            color: AppColors.slate500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.navy,
          ),
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? accentColor;
  final bool boldValue;

  const _BreakdownRow({
    required this.label,
    required this.value,
    this.accentColor,
    this.boldValue = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: accentColor ?? AppColors.slate500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: boldValue ? FontWeight.w600 : FontWeight.w500,
            color: accentColor ?? AppColors.navy,
          ),
        ),
      ],
    );
  }
}

/// Painter barcode deterministik ringan (tanpa library eksternal) berdasarkan kode transaksi.
class _ReceiptBarcodePainter extends CustomPainter {
  final String seed;

  const _ReceiptBarcodePainter(this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.navy;
    final bytes = seed.isEmpty ? [48, 49, 50] : seed.codeUnits;

    double x = 0;
    var idx = 0;
    while (x < size.width - 2) {
      final hash = (bytes[idx % bytes.length] * 31 + idx * 17) & 0xFF;
      final barWidth = ((hash % 3) + 1).toDouble() * 1.3;
      final gapWidth = (((hash >> 2) % 2) + 1).toDouble() * 1.4;

      if (x + barWidth > size.width) break;
      canvas.drawRect(Rect.fromLTWH(x, 0, barWidth, size.height), paint);
      x += barWidth + gapWidth;
      idx++;
    }
  }

  @override
  bool shouldRepaint(covariant _ReceiptBarcodePainter oldDelegate) =>
      oldDelegate.seed != seed;
}
