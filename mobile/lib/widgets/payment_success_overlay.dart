import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/currency.dart';

/// Aksi yang dipilih kasir dari halaman Transaksi Berhasil.
enum PaymentSuccessAction {
  print,
  detail,
  shareWa,
  close,
}

/// Halaman penuh (ceremony) "Transaksi Berhasil" bergaya struk digital modern:
/// tipografi Swiss yang tegas, segel verifikasi vektor presisi (tanpa confetti/clutter),
/// kartu struk ber-perforasi, dan action bar bawah yang ramah ibu jari kasir.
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
    barrierDismissible: false,
    barrierLabel: 'PaymentSuccessCeremony',
    barrierColor: const Color(0xFF0E152B),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (dialogContext, _, __) {
      return _PaymentSuccessCeremonyPage(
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
    transitionBuilder: (_, anim, __, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _PaymentSuccessCeremonyPage extends StatefulWidget {
  const _PaymentSuccessCeremonyPage({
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
  State<_PaymentSuccessCeremonyPage> createState() =>
      _PaymentSuccessCeremonyPageState();
}

class _PaymentSuccessCeremonyPageState
    extends State<_PaymentSuccessCeremonyPage>
    with TickerProviderStateMixin {
  static const Color _canvasBg = Color(0xFFF3F4F6);
  static const Color _navy = Color(0xFF131A38);
  static const Color _ink = Color(0xFF0F172A);
  static const Color _muted = Color(0xFF64748B);
  static const Color _border = Color(0xFFE5E7EB);
  static const Color _emerald = Color(0xFF0D9468);
  static const Color _emeraldTint = Color(0xFFECFDF5);
  static const Color _emeraldText = Color(0xFF065F46);

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  late final AnimationController _controller;
  late final AnimationController _loopController;
  late final Animation<double> _sealScale;
  late final Animation<double> _checkDraw;
  late final Animation<double> _amountProgress;
  late final Animation<double> _ticketOpacity;
  late final Animation<Offset> _ticketSlide;

  bool _copiedRef = false;
  bool _hapticTickFired = false;
  late final DateTime _timestamp;

  @override
  void initState() {
    super.initState();
    _timestamp = DateTime.now();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    _sealScale = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.42, curve: Curves.easeOutBack),
    );
    _checkDraw = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.24, 0.68, curve: Curves.easeOutCubic),
    );
    _amountProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.16, 0.72, curve: Curves.easeOutCubic),
    );
    _ticketOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.08, 0.50, curve: Curves.easeOut),
    );
    _ticketSlide = Tween<Offset>(
      begin: const Offset(0, 0.03),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.08, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    _controller.addListener(_onTick);
  }

  void _onTick() {
    if (!_hapticTickFired && _controller.value >= 0.62) {
      _hapticTickFired = true;
      HapticFeedback.selectionClick();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_controller.isAnimating && _controller.value == 0) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
        _loopController.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    _loopController.dispose();
    super.dispose();
  }

  String _formatTimestamp(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final d = dt.day.toString().padLeft(2, '0');
    final m = months[dt.month - 1];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d $m ${dt.year}, $hh:$mm';
  }

  Future<void> _copyInvoice(String invoice) async {
    await Clipboard.setData(ClipboardData(text: invoice));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copiedRef = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedRef = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final method = widget.paymentMethod?.trim() ?? '';
    final invoice = widget.invoiceId?.trim() ?? '';
    final hasChange = (widget.changeAmount ?? 0) > 0;

    return Scaffold(
      backgroundColor: _canvasBg,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar minimal: branding halus + tombol tutup
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _emeraldTint,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: _emerald,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'PEMBAYARAN LUNAS',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: _emeraldText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () =>
                        Navigator.of(context).pop(PaymentSuccessAction.close),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: _muted,
                      size: 22,
                    ),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
            ),

            // Area Struk Digital di tengah
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: FadeTransition(
                      opacity: _ticketOpacity,
                      child: SlideTransition(
                        position: _ticketSlide,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: _border),
                            boxShadow: [
                              BoxShadow(
                                color: _navy.withValues(alpha: 0.06),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Bagian Atas Tiket: Segel + Judul + Nominal Utama
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 28, 24, 22),
                                child: Column(
                                  children: [
                                    // Segel verifikasi emerald dengan animasi loop halus (breathing halo + sheen)
                                    ScaleTransition(
                                      scale: _sealScale,
                                      child: SizedBox(
                                        width: 108,
                                        height: 108,
                                        child: AnimatedBuilder(
                                          animation: Listenable.merge([
                                            _checkDraw,
                                            _loopController,
                                          ]),
                                          builder: (_, __) {
                                            final t = _loopController.value;
                                            // Breathe lembut 1.0 -> 1.045 -> 1.0
                                            final wave = t < 0.5
                                                ? Curves.easeInOut
                                                    .transform(t * 2)
                                                : Curves.easeInOut
                                                    .transform((1 - t) * 2);
                                            final breatheScale =
                                                1.0 + (0.045 * wave);

                                            return Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                CustomPaint(
                                                  size: const Size(108, 108),
                                                  painter: _BreathingHaloPainter(
                                                    progress: t,
                                                    color: _emerald,
                                                  ),
                                                ),
                                                Transform.scale(
                                                  scale: breatheScale,
                                                  child: ClipOval(
                                                    child: Container(
                                                      width: 68,
                                                      height: 68,
                                                      decoration: BoxDecoration(
                                                        color: _emerald,
                                                        shape: BoxShape.circle,
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: _emerald
                                                                .withValues(
                                                              alpha: 0.28,
                                                            ),
                                                            blurRadius: 16,
                                                            offset:
                                                                const Offset(
                                                              0,
                                                              6,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      child: Stack(
                                                        fit: StackFit.expand,
                                                        children: [
                                                          CustomPaint(
                                                            painter:
                                                                _SealSheenPainter(
                                                              progress: t,
                                                            ),
                                                          ),
                                                          CustomPaint(
                                                            painter:
                                                                _PrecisionCheckPainter(
                                                              progress:
                                                                  _checkDraw
                                                                      .value,
                                                              color:
                                                                  Colors.white,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),

                                    Text(
                                      widget.title,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.4,
                                        color: _ink,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      widget.subtitle,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: _muted,
                                        height: 1.35,
                                      ),
                                    ),
                                    const SizedBox(height: 20),

                                    // Nominal utama besar & tegas
                                    AnimatedBuilder(
                                      animation: _amountProgress,
                                      builder: (_, __) {
                                        final t = _amountProgress.value;
                                        final displayAmount = t >= 0.99
                                            ? widget.amount
                                            : widget.amount * (0.72 + 0.28 * t);
                                        return FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            formatRupiah(displayAmount),
                                            style: const TextStyle(
                                              fontSize: 34,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -1.1,
                                              color: _navy,
                                              fontFeatures: _tabular,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),

                              // Garis Perforasi Tiket (Notch Kiri & Kanan + Garis Putus-Putus)
                              const _TicketPerforationDivider(
                                notchColor: _canvasBg,
                                lineColor: _border,
                              ),

                              // Bagian Bawah Tiket: Metadata Transaksi Rapi
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 18, 24, 24),
                                child: Column(
                                  children: [
                                    if (hasChange) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 11,
                                        ),
                                        margin:
                                            const EdgeInsets.only(bottom: 14),
                                        decoration: BoxDecoration(
                                          color: _emeraldTint,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: _emerald
                                                .withValues(alpha: 0.22),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Expanded(
                                              child: Text(
                                                'Kembalian Pelanggan',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: _emeraldText,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              formatRupiah(
                                                widget.changeAmount!,
                                              ),
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800,
                                                color: _emeraldText,
                                                fontFeatures: _tabular,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    if (method.isNotEmpty) ...[
                                      _ReceiptMetaRow(
                                        label: 'Metode Bayar',
                                        value: method,
                                      ),
                                      const SizedBox(height: 11),
                                    ],
                                    if (invoice.isNotEmpty) ...[
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            'No. Referensi',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: _muted,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Align(
                                              alignment: Alignment.centerRight,
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                onTap: () =>
                                                    _copyInvoice(invoice),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        '#$invoice',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: _ink,
                                                          fontFeatures:
                                                              _tabular,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Icon(
                                                      _copiedRef
                                                          ? Icons.check_rounded
                                                          : Icons
                                                              .copy_all_rounded,
                                                      size: 14,
                                                      color: _copiedRef
                                                          ? _emerald
                                                          : _muted,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 11),
                                    ],
                                    _ReceiptMetaRow(
                                      label: 'Waktu',
                                      value: _formatTimestamp(_timestamp),
                                    ),
                                  ],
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
            ),

            // Bottom Action Bar (1 tombol utama yang tegas & fokus)
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: _border)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context)
                          .pop(PaymentSuccessAction.print),
                      icon: Icon(widget.primaryIcon, size: 19),
                      label: Text(
                        widget.primaryLabel,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: _navy,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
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

class _ReceiptMetaRow extends StatelessWidget {
  const _ReceiptMetaRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// Pemisah struk dengan lekukan setengah lingkaran di kiri & kanan + garis putus-putus.
class _TicketPerforationDivider extends StatelessWidget {
  const _TicketPerforationDivider({
    required this.notchColor,
    required this.lineColor,
  });

  final Color notchColor;
  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: CustomPaint(
              size: const Size(double.infinity, 1),
              painter: _DashedLinePainter(color: lineColor),
            ),
          ),
          Positioned(
            left: -11,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: notchColor,
                shape: BoxShape.circle,
                border: Border.all(color: lineColor),
              ),
            ),
          ),
          Positioned(
            right: -11,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: notchColor,
                shape: BoxShape.circle,
                border: Border.all(color: lineColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    const dashWidth = 6.0;
    const dashSpace = 5.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset((x + dashWidth).clamp(0, size.width), size.height / 2),
        paint,
      );
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _PrecisionCheckPainter extends CustomPainter {
  const _PrecisionCheckPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final p1 = Offset(size.width * 0.28, size.height * 0.52);
    final p2 = Offset(size.width * 0.44, size.height * 0.67);
    final p3 = Offset(size.width * 0.73, size.height * 0.36);

    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy);

    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;

    final metric = metrics.first;
    final extracted = metric.extractPath(
      0,
      metric.length * progress.clamp(0.0, 1.0),
    );

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(extracted, paint);
  }

  @override
  bool shouldRepaint(covariant _PrecisionCheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Halo melingkar halus yang mengembang & memudar terus-menerus (loop elegan).
class _BreathingHaloPainter extends CustomPainter {
  const _BreathingHaloPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseR = size.width * 0.31;
    final maxR = size.width * 0.49;

    // Dua gelombang halus dengan jeda fase 0.5 agar loop terasa mulus tanpa putus
    for (final offset in const [0.0, 0.5]) {
      final t = (progress + offset) % 1.0;
      final eased = Curves.easeOutCubic.transform(t);
      final radius = baseR + (maxR - baseR) * eased;
      final alpha = (1.0 - eased) * 0.24;

      final fillPaint = Paint()
        ..color = color.withValues(alpha: alpha * 0.55)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, radius, fillPaint);

      final ringPaint = Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(center, radius, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BreathingHaloPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Kilau cahaya diagonal tipis yang menyapu segel verifikasi secara berkala.
class _SealSheenPainter extends CustomPainter {
  const _SealSheenPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    // Kilau melintas di rentang 0.15..0.55 dari setiap siklus loop
    if (progress < 0.15 || progress > 0.55) return;
    final localT = ((progress - 0.15) / 0.40).clamp(0.0, 1.0);
    final eased = Curves.easeInOut.transform(localT);

    final dx = -size.width * 0.6 + (size.width * 2.2 * eased);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.24),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(dx - 16, 0, 32, size.height));

    canvas.save();
    canvas.translate(dx, 0);
    canvas.rotate(0.35);
    canvas.drawRect(Rect.fromLTWH(-12, -20, 24, size.height + 40), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SealSheenPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
