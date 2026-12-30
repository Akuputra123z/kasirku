import 'dart:math' as math;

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

/// Dialog modern "Transaksi Berhasil!" dengan animasi vector checkmark,
/// pulse rings, burst confetti lembut, count-up nominal, dan tombol aksi cepat.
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
    barrierColor: const Color(0xFF0B1126).withValues(alpha: 0.62),
    transitionDuration: const Duration(milliseconds: 340),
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
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final fade = CurvedAnimation(
        parent: anim1,
        curve: Curves.easeOut,
      );

      return FadeTransition(
        opacity: fade,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(scale),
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
    extends State<_PaymentSuccessDialogContent>
    with SingleTickerProviderStateMixin {
  static const Color _navy = Color(0xFF131A38);
  static const Color _gold = Color(0xFFF4B942);
  static const Color _emerald = Color(0xFF10B981);
  static const Color _emeraldDeep = Color(0xFF059669);
  static const Color _muted = Color(0xFF64748B);
  static const Color _cardBg = Color(0xFFF8FAFC);
  static const Color _border = Color(0xFFE2E8F0);

  late final AnimationController _controller;
  late final Animation<double> _badgeScale;
  late final Animation<double> _ringProgress;
  late final Animation<double> _checkProgress;
  late final Animation<double> _confettiProgress;
  late final Animation<double> _contentOpacity;
  late final Animation<Offset> _contentSlide;
  late final Animation<double> _amountProgress;
  late final Animation<double> _actionsOpacity;
  late final Animation<Offset> _actionsSlide;

  bool _sharingWa = false;
  bool _secondHapticFired = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );

    _badgeScale = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.36, curve: Curves.easeOutBack),
    );
    _ringProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.08, 0.72, curve: Curves.easeOutCubic),
    );
    _checkProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.20, 0.56, curve: Curves.easeInOutCubic),
    );
    _confettiProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.18, 1.0, curve: Curves.easeOutQuart),
    );
    _contentOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.16, 0.52, curve: Curves.easeOut),
    );
    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.16, 0.56, curve: Curves.easeOutCubic),
      ),
    );
    _amountProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.20, 0.70, curve: Curves.easeOutCubic),
    );
    _actionsOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.36, 0.72, curve: Curves.easeOut),
    );
    _actionsSlide = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.36, 0.76, curve: Curves.easeOutCubic),
      ),
    );

    _controller.addListener(_onTick);
  }

  void _onTick() {
    if (!_secondHapticFired && _controller.value >= 0.48) {
      _secondHapticFired = true;
      HapticFeedback.lightImpact();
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
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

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
              content:
                  Text('Gagal menyiapkan PDF struk. Coba dari Detail Struk.'),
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
        padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 368),
          child: Dialog(
            insetPadding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            elevation: 20,
            backgroundColor: Colors.white,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Subtle top emerald-gold aura inside card
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        height: 118,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              _emerald.withValues(alpha: 0.10),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Confetti Burst Layer behind floating check badge
                Positioned(
                  top: -92,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _confettiProgress,
                      builder: (_, __) => CustomPaint(
                        size: const Size(double.infinity, 170),
                        painter: _ConfettiBurstPainter(
                          progress: _confettiProgress.value,
                        ),
                      ),
                    ),
                  ),
                ),

                // Expanding Pulse Rings + Animated Vector Checkmark Badge
                Positioned(
                  top: -54,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: SizedBox(
                      width: 116,
                      height: 116,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: _ringProgress,
                            builder: (_, __) => CustomPaint(
                              size: const Size(116, 116),
                              painter: _PulseRingsPainter(
                                progress: _ringProgress.value,
                                color: _emerald,
                              ),
                            ),
                          ),
                          ScaleTransition(
                            scale: _badgeScale,
                            child: Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [_emerald, _emeraldDeep],
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 4.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _emerald.withValues(alpha: 0.36),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: AnimatedBuilder(
                                animation: _checkProgress,
                                builder: (_, __) => CustomPaint(
                                  painter: _AnimatedCheckPainter(
                                    progress: _checkProgress.value,
                                    color: Colors.white,
                                    strokeWidth: 4.6,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Tombol Close di pojok kanan atas
                Positioned(
                  right: 10,
                  top: 10,
                  child: IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF94A3B8),
                      size: 22,
                    ),
                    tooltip: 'Tutup',
                    onPressed: () =>
                        Navigator.of(context).pop(PaymentSuccessAction.close),
                  ),
                ),

                // Main Content
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 46, 22, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 1. Ilustrasi Maskot MejaKas
                      FadeTransition(
                        opacity: _contentOpacity,
                        child: SlideTransition(
                          position: _contentSlide,
                          child: Column(
                            children: [
                              Image.asset(
                                'assets/images/hero_illustration.png',
                                height: 112,
                                fit: BoxFit.contain,
                                gaplessPlayback: true,
                                filterQuality: FilterQuality.medium,
                                semanticLabel:
                                    'Maskot MejaKas transaksi berhasil',
                              ),
                              const SizedBox(height: 10),

                              // 2. Judul & Subtitle
                              Text(
                                widget.title,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.45,
                                  color: _navy,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                widget.subtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: _muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3. Receipt-style Summary Card dengan Count-Up Nominal
                      FadeTransition(
                        opacity: _contentOpacity,
                        child: SlideTransition(
                          position: _contentSlide,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _cardBg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: _border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Total Pembayaran',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _muted,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _emerald.withValues(alpha: 0.12),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: const Text(
                                        'LUNAS',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.6,
                                          color: _emeraldDeep,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                AnimatedBuilder(
                                  animation: _amountProgress,
                                  builder: (_, __) {
                                    final animatedVal = widget.amount *
                                        _amountProgress.value;
                                    final displayVal =
                                        _amountProgress.value >= 0.99
                                            ? widget.amount
                                            : animatedVal;
                                    return Text(
                                      formatRupiah(displayVal),
                                      style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.6,
                                        color: _navy,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                                if (hasMetaRows) ...[
                                  const SizedBox(height: 12),
                                  const _DashedDivider(color: _border),
                                  const SizedBox(height: 12),
                                ],
                                if (method.isNotEmpty)
                                  _SummaryMetaRow(
                                    label: 'Metode',
                                    value: method,
                                  ),
                                if (hasChange) ...[
                                  const SizedBox(height: 7),
                                  _SummaryMetaRow(
                                    label: 'Kembalian',
                                    value: formatRupiah(widget.changeAmount!),
                                    valueColor: _emeraldDeep,
                                  ),
                                ],
                                if (invoice.isNotEmpty) ...[
                                  const SizedBox(height: 7),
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
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 4. Tombol Aksi (Staggered Entrance)
                      FadeTransition(
                        opacity: _actionsOpacity,
                        child: SlideTransition(
                          position: _actionsSlide,
                          child: Column(
                            children: [
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton.icon(
                                  onPressed: () => Navigator.of(context)
                                      .pop(PaymentSuccessAction.print),
                                  icon: Icon(
                                    widget.primaryIcon,
                                    size: 18,
                                    color: _gold,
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
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    elevation: 0,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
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
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                      ),
                                      child: Text(
                                        widget.detailLabel,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (widget.showShareWa) ...[
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed:
                                            _sharingWa ? null : _handleShareWa,
                                        icon: _sharingWa
                                            ? const SizedBox(
                                                width: 14,
                                                height: 14,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: _navy,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.share_rounded,
                                                size: 15,
                                              ),
                                        label: Text(
                                          _sharingWa
                                              ? 'Menyiapkan...'
                                              : 'Kirim WA',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: _navy,
                                          side:
                                              const BorderSide(color: _border),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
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

/// Menggambar stroke centang vector secara mulus mengikuti PathMetrics.
class _AnimatedCheckPainter extends CustomPainter {
  const _AnimatedCheckPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final path = Path()
      ..moveTo(size.width * 0.28, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.67)
      ..lineTo(size.width * 0.73, size.height * 0.35);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final metric in path.computeMetrics()) {
      final extract = metric.extractPath(0, metric.length * progress);
      canvas.drawPath(extract, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AnimatedCheckPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Dual expanding radar rings di belakang lencana centang.
class _PulseRingsPainter extends CustomPainter {
  const _PulseRingsPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = Offset(size.width / 2, size.height / 2);

    void drawRing(double t, double maxRadius, double stroke) {
      if (t <= 0 || t >= 1) return;
      final radius = 34 + (maxRadius - 34) * t;
      final alpha = (1 - t).clamp(0.0, 1.0) * 0.32;
      final paint = Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke * (1 - t * 0.45);
      canvas.drawCircle(center, radius, paint);
    }

    drawRing(progress, size.width * 0.50, 3.0);
    drawRing(((progress - 0.18) / 0.82).clamp(0.0, 1.0), size.width * 0.44, 2.0);
  }

  @override
  bool shouldRepaint(covariant _PulseRingsPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Confetti burst geometris halus dalam warna brand MejaKas.
class _ConfettiBurstPainter extends CustomPainter {
  const _ConfettiBurstPainter({required this.progress});

  final double progress;

  static const _colors = [
    Color(0xFFF4B942), // MejaKas Gold
    Color(0xFF10B981), // Emerald
    Color(0xFF131A38), // Navy
    Color(0xFF38BDF8), // Sky
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;

    final origin = Offset(size.width / 2, size.height * 0.46);
    final fade = progress < 0.65
        ? 1.0
        : (1 - ((progress - 0.65) / 0.35)).clamp(0.0, 1.0);

    const count = 16;
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 + (i.isEven ? 0.14 : -0.11);
      final speed = 58.0 + (i % 4) * 18.0;
      final dx = math.cos(angle) * speed * progress;
      final dy =
          math.sin(angle) * speed * progress + (progress * progress * 34.0);
      final pos = origin + Offset(dx, dy);

      final paint = Paint()
        ..color = _colors[i % _colors.length].withValues(alpha: fade * 0.9);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle + progress * 3.2);
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, 3.2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4.5, -2.0, 9.0, 4.0),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        const dashWidth = 5.0;
        const dashSpace = 4.0;
        final count =
            (constraints.maxWidth / (dashWidth + dashSpace)).floor().clamp(1, 80);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => SizedBox(
              width: dashWidth,
              height: 1,
              child: DecoratedBox(decoration: BoxDecoration(color: color)),
            ),
          ),
        );
      },
    );
  }
}

class _SummaryMetaRow extends StatelessWidget {
  const _SummaryMetaRow({
    required this.label,
    required this.value,
    this.valueColor = const Color(0xFF131A38),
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
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
