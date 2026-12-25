import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';

/// Menormalkan nomor HP Indonesia ke format internasional `62...` untuk `wa.me`.
String normalizeWhatsAppPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  if (digits.startsWith('0')) return '62${digits.substring(1)}';
  if (digits.startsWith('62')) return digits;
  if (digits.startsWith('8')) return '62$digits';
  return digits;
}

/// Membuka chat WhatsApp langsung ke nomor pelanggan (`https://wa.me/62...`)
/// dengan pesan pengingat kasbon yang sudah terisi rapi. Jika nomor HP kosong
/// atau WhatsApp tidak tersedia, otomatis fallback ke Share Sheet / Clipboard.
Future<void> launchKasbonWhatsAppReminder({
  required String storeName,
  required String customerName,
  required String customerPhone,
  required double totalBalance,
  List<String> invoiceLines = const [],
  void Function(String message)? onNotice,
}) async {
  final buf = StringBuffer()
    ..writeln('Halo Kak $customerName,')
    ..writeln(
      'Kami dari *$storeName* ingin menginformasikan catatan kasbon yang masih berjalan:',
    )
    ..writeln();

  if (invoiceLines.isNotEmpty) {
    for (final line in invoiceLines) {
      buf.writeln(line);
    }
    buf.writeln();
  }

  buf
    ..writeln('*Total Sisa: ${formatRupiah(totalBalance)}*')
    ..writeln()
    ..writeln(
      'Pembayaran bisa dilakukan langsung di kasir atau transfer. Terima kasih banyak ya Kak!',
    );

  final message = buf.toString();
  final phone = normalizeWhatsAppPhone(customerPhone);

  if (phone.length >= 9) {
    final uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return;
    } catch (_) {
      // Fallback ke Share Sheet
    }
  }

  try {
    await Share.share(message);
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: message));
    onNotice?.call('Pesan pengingat WA disalin ke clipboard.');
  }
}

/// Bottom sheet Buku Kasbon per pelanggan: lihat daftar piutang,
/// bayar cicilan/lunasi, catat kasbon manual, dan 1-klik Tagih via WA.
Future<bool> showCustomerKasbonSheet(
  BuildContext context, {
  required int customerId,
  required String customerName,
  required String customerPhone,
  required String storeName,
}) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CustomerKasbonSheetBody(
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      storeName: storeName,
    ),
  );
  return changed == true;
}

class _CustomerKasbonSheetBody extends StatefulWidget {
  const _CustomerKasbonSheetBody({
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.storeName,
  });

  final int customerId;
  final String customerName;
  final String customerPhone;
  final String storeName;

  @override
  State<_CustomerKasbonSheetBody> createState() =>
      _CustomerKasbonSheetBodyState();
}

class _CustomerKasbonSheetBodyState extends State<_CustomerKasbonSheetBody> {
  bool _loading = true;
  bool _changed = false;
  double _balance = 0;
  List<Map<String, dynamic>> _items = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await context
          .read<AuthProvider>()
          .api
          .get('/customers/${widget.customerId}/receivables');
      if (!mounted) return;
      setState(() {
        _balance = (res['receivable_balance'] as num?)?.toDouble() ?? 0;
        _items = ((res['receivables'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? AppColors.danger : AppColors.navy,
        ),
      );
  }

  Future<void> _shareReminderWa() async {
    final openLines = _items
        .where((e) => e['status'] != 'paid')
        .map(
          (e) =>
              '• ${e['invoice_code']}: ${formatRupiah((e['remaining_amount'] as num?)?.toDouble() ?? 0)}',
        )
        .toList();

    await launchKasbonWhatsAppReminder(
      storeName: widget.storeName,
      customerName: widget.customerName,
      customerPhone: widget.customerPhone,
      totalBalance: _balance,
      invoiceLines: openLines,
      onNotice: _toast,
    );
  }

  Future<void> _openPayDialog(Map<String, dynamic> rec) async {
    final id = (rec['id'] as num).toInt();
    final remaining = (rec['remaining_amount'] as num?)?.toDouble() ?? 0;
    final amountCtrl = TextEditingController(text: remaining.round().toString());
    String method = 'Tunai';
    bool saving = false;
    String? err;

    final paid = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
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
                Text(
                  'Bayar Kasbon ${rec['invoice_code']}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sisa tagihan: ${formatRupiah(remaining)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.danger,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amountCtrl,
                  enabled: !saving,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Nominal Bayar / Cicilan',
                    prefixText: 'Rp ',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: ['Tunai', 'Transfer', 'QRIS'].map((m) {
                    final sel = method == m;
                    return ChoiceChip(
                      label: Text(m),
                      selected: sel,
                      showCheckmark: false,
                      selectedColor: AppColors.navy,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: sel ? Colors.white : AppColors.ink,
                      ),
                      onSelected: saving ? null : (_) => setS(() => method = m),
                    );
                  }).toList(),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    err!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final amt = double.tryParse(amountCtrl.text) ?? 0;
                            if (amt < 100 || amt > remaining) {
                              setS(
                                () => err =
                                    'Nominal harus antara Rp 100 dan ${formatRupiah(remaining)}.',
                              );
                              return;
                            }
                            setS(() {
                              saving = true;
                              err = null;
                            });
                            try {
                              await context.read<AuthProvider>().api.post(
                                '/customers/receivables/$id/pay',
                                data: {
                                  'amount': amt,
                                  'payment_method': method,
                                },
                              );
                              if (ctx.mounted) Navigator.of(ctx).pop(true);
                            } catch (e) {
                              setS(() {
                                saving = false;
                                err =
                                    e.toString().replaceFirst('Exception: ', '');
                              });
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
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
                            'Simpan Pembayaran',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 400), amountCtrl.dispose);

    if (paid == true && mounted) {
      _changed = true;
      _toast('Pembayaran kasbon tercatat.');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_changed);
      },
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Buku Kasbon · ${widget.customerName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                            ),
                          ),
                          if (widget.customerPhone.isNotEmpty)
                            Text(
                              widget.customerPhone,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.slate500,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_balance > 0)
                      OutlinedButton.icon(
                        onPressed: _shareReminderWa,
                        icon: const Icon(
                          Icons.share_rounded,
                          size: 15,
                          color: AppColors.green,
                        ),
                        label: const Text(
                          'Tagih WA',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.green,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: AppColors.green.withValues(alpha: 0.4),
                          ),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Total balance summary
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _balance > 0
                        ? const Color(0xFFFEF2F2)
                        : AppColors.greenSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _balance > 0
                          ? AppColors.danger.withValues(alpha: 0.25)
                          : AppColors.green.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Sisa Kasbon',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        formatRupiah(_balance),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _balance > 0
                              ? AppColors.danger
                              : AppColors.green,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.navy),
                    ),
                  )
                else if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.danger),
                    ),
                  )
                else if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Text(
                      'Belum ada catatan kasbon untuk pelanggan ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.slate500,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final rec = _items[i];
                        final status = (rec['status'] ?? 'unpaid') as String;
                        final isPaid = status == 'paid';
                        final total =
                            (rec['total_amount'] as num?)?.toDouble() ?? 0;
                        final remaining =
                            (rec['remaining_amount'] as num?)?.toDouble() ?? 0;
                        final notes = (rec['notes'] ?? '') as String;

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.slate50,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    (rec['invoice_code'] ?? '-') as String,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isPaid
                                          ? AppColors.greenSoft
                                          : AppColors.orangeSoft,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      isPaid
                                          ? 'LUNAS'
                                          : status == 'partial'
                                              ? 'CICILAN'
                                              : 'BELUM BAYAR',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: isPaid
                                            ? AppColors.green
                                            : AppColors.amberDeep,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Total ${formatRupiah(total)} · Sisa ${formatRupiah(remaining)}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              if (notes.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  notes,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.slate500,
                                  ),
                                ),
                              ],
                              if (!isPaid) ...[
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  height: 38,
                                  child: FilledButton(
                                    onPressed: () => _openPayDialog(rec),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.navy,
                                      foregroundColor: Colors.white,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: const Text(
                                      'Bayar Cicilan / Lunasi',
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
}
