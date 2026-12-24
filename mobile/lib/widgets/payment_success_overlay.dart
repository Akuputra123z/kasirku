import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/currency.dart';

/// Aksi yang dipilih kasir dari dialog Transaksi Berhasil.
enum PaymentSuccessAction {
  print,
  detail,
  shareWa,
  close,
}

/// Dialog modern "Transaksi Berhasil!" dengan lencana centang mengambang,
/// ilustrasi maskot MejaKas, ringkasan pembayaran, dan tombol aksi cepat.
Future<PaymentSuccessAction?> showPaymentSuccessAnimation(
  BuildContext context, {
  required double amount,
  String? paymentMethod,
  double? changeAmount,
  String? invoiceId,
  String title = 'Transaksi Berhasil!',
  String subtitle = 'Pembayaran telah sukses diterima',
  String primaryLabel = 'Cetak Struk & Selesai',
  IconData primaryIcon = Icons.print_rounded,
  String detailLabel = 'Detail Struk',
  bool showShareWa = true,
  Future<void> Function()? onShareWa,
}) {
  HapticFeedback.mediumImpact();

  return showGeneralDialog<PaymentSuccessAction>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'SuccessDialog',
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 360),
    pageBuilder: (dialogContext, _, __) {
      return _PaymentSuccessDialogContent(
        amount: amount,
        paymentMethod: paymentMethod,
        changeAmount: changeAmount,
        invoiceId: invoiceId,
        title: title,
        subtitle: subtitle,
        primaryLabel: primaryLabel,
        primaryIcon: primaryIcon,
        detailLabel: detailLabel,
        showShareWa: showShareWa,
        onShareWa: onShareWa,
      );
    },
    transitionBuilder: (_, anim1, __, child) {
      final disableAnim = MediaQuery.disableAnimationsOf(context);
      if (disableAnim) return child;

      final scale = CurvedAnimation(
        parent: anim1,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      final fade = CurvedAnimation(
        parent: anim1,
        curve: Curves.easeOut,
      );

      return FadeTransition(
        opacity: fade,
        child: ScaleTransition(
          scale: scale,
          child: child,
        ),
      );
    },
  );
}

class _PaymentSuccessDialogContent extends StatefulWidget {
  const _PaymentSuccessDialogContent({
    required this.amount,
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
    required this.primaryIcon,
    required this.detailLabel,
    required this.showShareWa,
    this.paymentMethod,
    this.changeAmount,
    this.invoiceId,
    this.onShareWa,
  });

  final double amount;
  final String? paymentMethod;
  final double? changeAmount;
  final String? invoiceId;
  final String title;
  final String subtitle;
  final String primaryLabel;
  final IconData primaryIcon;
  final String detailLabel;
  final bool showShareWa;
  final Future<void> Function()? onShareWa;

  @override
  State<_PaymentSuccessDialogContent> createState() =>
      _PaymentSuccessDialogContentState();
}

class _PaymentSuccessDialogContentState
    extends State<_PaymentSuccessDialogContent> {
  static const Color _navy = Color(0xFF111D4A);
  static const Color _emerald = Color(0xFF10B981);
  static const Color _muted = Color(0xFF64748B);
  static const Color _cardBg = Color(0xFFF8FAFC);
  static const Color _border = Color(0xFFE2E8F0);

  bool _sharingWa = false;

  Future<void> _handleShareWa() async {
    if (_sharingWa) return;
    if (widget.onShareWa == null) {
      Navigator.of(context).pop(PaymentSuccessAction.shareWa);
      return;
    }
    setState(() => _sharingWa = true);
    try {
      await widget.onShareWa!();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Gagal menyiapkan PDF struk. Coba dari Detail Struk.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _sharingWa = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final method = widget.paymentMethod?.trim() ?? '';
    final invoice = widget.invoiceId?.trim() ?? '';
    final hasChange = (widget.changeAmount ?? 0) > 0;
    final hasMetaRows = method.isNotEmpty || invoice.isNotEmpty || hasChange;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Dialog(
            insetPadding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            elevation: 16,
            backgroundColor: Colors.white,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Tombol Close di pojok kanan atas
                  Positioned(
                    right: -8,
                    top: -10,
                    child: IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.grey,
                        size: 22,
                      ),
                      tooltip: 'Tutup',
                      onPressed: () =>
                          Navigator.of(context).pop(PaymentSuccessAction.close),
                    ),
                  ),

                  // Lencana Centang Floating di Atas
                  Positioned(
                    top: -60,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: _emerald,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: [
                            BoxShadow(
                              color: _emerald.withValues(alpha: 0.32),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 40,
                        ),
                      ),
                    ),
                  ),

                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 16),

                      // 1. Ilustrasi Maskot MejaKas
                      Image.asset(
                        'assets/images/hero_illustration.png',
                        height: 132,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                        semanticLabel: 'Maskot MejaKas transaksi berhasil',
                      ),
                      const SizedBox(height: 12),

                      // 2. Judul & Subtitle
                      Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: _navy,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.subtitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: _muted,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3. Mini Summary Card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Total Pembayaran',
                              style: TextStyle(
                                fontSize: 12,
                                color: _muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatRupiah(widget.amount),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: _navy,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            if (hasMetaRows) ...[
                              const SizedBox(height: 12),
                              const Divider(height: 1, color: _border),
                              const SizedBox(height: 12),
                            ],
                            if (method.isNotEmpty)
                              _SummaryMetaRow(
                                label: 'Metode',
                                value: method,
                              ),
                            if (hasChange) ...[
                              const SizedBox(height: 6),
                              _SummaryMetaRow(
                                label: 'Kembalian',
                                value: formatRupiah(widget.changeAmount!),
                                valueColor: _emerald,
                              ),
                            ],
                            if (invoice.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              _SummaryMetaRow(
                                label: 'Invoice ID',
                                value: invoice.startsWith('#')
                                    ? invoice
                                    : '#$invoice',
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 4. Tombol Utama: Cetak Struk & Selesai
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.of(context)
                              .pop(PaymentSuccessAction.print),
                          icon: Icon(
                            widget.primaryIcon,
                            size: 18,
                            color: Colors.white,
                          ),
                          label: Text(
                            widget.primaryLabel,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _navy,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 5. Tombol Sekunder: Detail Struk & Kirim WA
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context)
                                  .pop(PaymentSuccessAction.detail),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _navy,
                                side: const BorderSide(color: _border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                              ),
                              child: Text(
                                widget.detailLabel,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          if (widget.showShareWa) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _sharingWa ? null : _handleShareWa,
                                icon: _sharingWa
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: _navy,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.share_rounded,
                                        size: 15,
                                      ),
                                label: Text(
                                  _sharingWa ? 'Menyiapkan...' : 'Kirim WA',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _navy,
                                  side: const BorderSide(color: _border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryMetaRow extends StatelessWidget {
  const _SummaryMetaRow({
    required this.label,
    required this.value,
    this.valueColor = const Color(0xFF111D4A),
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
