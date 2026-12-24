import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../utils/currency.dart';

/// Menampilkan overlay animasi "Pembayaran Berhasil" bergaya minimalis modern
/// (halo ripple halus + vector checkmark tergambar + haptic feedback), lalu
/// otomatis menutup setelah [autoCloseDuration] (atau langsung jika disentuh)
/// agar alur kasir menuju struk tetap cepat.
Future<void> showPaymentSuccessAnimation(
  BuildContext context, {
  required double amount,
  String? paymentMethod,
  double? changeAmount,
  String title = 'Pembayaran Berhasil',
  String? subtitle,
  String actionLabel = 'Lihat Struk',
  Duration autoCloseDuration = const Duration(milliseconds: 1450),
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: title,
    barrierColor: const Color(0xFF0F172A).withValues(alpha: 0.42),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, __) {
      return _PaymentSuccessDialog(
        amount: amount,
        paymentMethod: paymentMethod,
        changeAmount: changeAmount,
        title: title,
        subtitle: subtitle,
        actionLabel: actionLabel,
        autoCloseDuration: autoCloseDuration,
      );
    },
    transitionBuilder: (_, animation, __, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _PaymentSuccessDialog extends StatefulWidget {
  const _PaymentSuccessDialog({
    required this.amount,
    required this.title,
    required this.actionLabel,
    required this.autoCloseDuration,
    this.paymentMethod,
    this.changeAmount,
    this.subtitle,
  });

  final double amount;
  final String? paymentMethod;
  final double? changeAmount;
  final String title;
  final String? subtitle;
  final String actionLabel;
  final Duration autoCloseDuration;

  @override
  State<_PaymentSuccessDialog> createState() => _PaymentSuccessDialogState();
}

class _PaymentSuccessDialogState extends State<_PaymentSuccessDialog>
    with TickerProviderStateMixin {
  late final AnimationController _enterCtrl;
  late final AnimationController _timerCtrl;
  bool _hapticFired = false;
  bool _dismissed = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    );
    _timerCtrl = AnimationController(
      vsync: this,
      duration: widget.autoCloseDuration,
    );

    _enterCtrl.addListener(() {
      if (!_hapticFired && _enterCtrl.value >= 0.68) {
        _hapticFired = true;
        HapticFeedback.mediumImpact();
      }
    });

    _timerCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _dismiss();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _enterCtrl.value = 1.0;
      _timerCtrl.value = 1.0;
      Future<void>.delayed(const Duration(milliseconds: 250), _dismiss);
    } else {
      _enterCtrl.forward();
      _timerCtrl.forward();
    }
  }

  void _dismiss() {
    if (_dismissed || !mounted) return;
    _dismissed = true;
    Navigator.of(context, rootNavigator: false).maybePop();
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    _timerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textFade = CurvedAnimation(
      parent: _enterCtrl,
      curve: const Interval(0.42, 0.85, curve: Curves.easeOutCubic),
    );
    final textSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(textFade);

    final hasChange = (widget.changeAmount ?? 0) > 0;
    final method = widget.paymentMethod?.trim() ?? '';

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Material(
          color: Colors.transparent,
          child: GestureDetector(
            onTap: _dismiss,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: AppColors.slate200),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.14),
                      blurRadius: 36,
                      offset: const Offset(0, 18),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 30, 24, 22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Precision checkmark badge
                          SizedBox(
                            width: 108,
                            height: 108,
                            child: AnimatedBuilder(
                              animation: _enterCtrl,
                              builder: (context, _) => CustomPaint(
                                painter: _CheckmarkBadgePainter(
                                  progress: _enterCtrl.value,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Title, amount & compact metadata
                          FadeTransition(
                            opacity: textFade,
                            child: SlideTransition(
                              position: textSlide,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    widget.title,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.3,
                                      color: AppColors.green,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    formatRupiah(widget.amount),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.8,
                                      color: AppColors.navy,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  if (method.isNotEmpty || hasChange) ...[
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.slate50,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: AppColors.slate200,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (method.isNotEmpty)
                                            Text(
                                              method,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.navy,
                                              ),
                                            ),
                                          if (method.isNotEmpty && hasChange)
                                            const Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 8,
                                              ),
                                              child: Text(
                                                '•',
                                                style: TextStyle(
                                                  color: AppColors.slate400,
                                                ),
                                              ),
                                            ),
                                          if (hasChange)
                                            Flexible(
                                              child: Text(
                                                'Kembalian ${formatRupiah(widget.changeAmount!)}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.slate600,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ] else if (widget.subtitle != null &&
                                      widget.subtitle!.trim().isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      widget.subtitle!.trim(),
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.slate500,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 18),
                                  Text(
                                    '${widget.actionLabel} →',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.slate400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Subtle auto-continue progress hairline
                    AnimatedBuilder(
                      animation: _timerCtrl,
                      builder: (context, _) => LinearProgressIndicator(
                        value: _timerCtrl.value,
                        minHeight: 3,
                        backgroundColor: AppColors.slate100,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.green,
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
    );
  }
}

class _CheckmarkBadgePainter extends CustomPainter {
  const _CheckmarkBadgePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width * 0.34;

    // 1. Subtle single expanding halo ring
    final ringT = Curves.easeOutCubic.transform(
      (progress / 0.72).clamp(0.0, 1.0),
    );
    if (ringT > 0 && ringT < 1) {
      final haloRadius = baseRadius + (size.width * 0.16 * ringT);
      final haloAlpha = (1.0 - ringT) * 0.28;
      canvas.drawCircle(
        center,
        haloRadius,
        Paint()
          ..color = AppColors.green.withValues(alpha: haloAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    // 2. Soft static tint ring behind badge
    final badgeT = Curves.easeOutBack.transform(
      ((progress - 0.05) / 0.40).clamp(0.0, 1.0),
    );
    if (badgeT <= 0) return;

    canvas.drawCircle(
      center,
      baseRadius * 1.18 * badgeT.clamp(0.0, 1.06),
      Paint()..color = AppColors.greenSoft,
    );

    // 3. Solid emerald circle
    canvas.drawCircle(
      center,
      baseRadius * badgeT.clamp(0.0, 1.05),
      Paint()..color = AppColors.green,
    );

    // 4. Precision vector checkmark drawn along path
    final checkT = Curves.easeOutCubic.transform(
      ((progress - 0.34) / 0.42).clamp(0.0, 1.0),
    );
    if (checkT <= 0) return;

    final r = baseRadius;
    final fullPath = Path()
      ..moveTo(center.dx - r * 0.40, center.dy + r * 0.02)
      ..lineTo(center.dx - r * 0.10, center.dy + r * 0.32)
      ..lineTo(center.dx + r * 0.44, center.dy - r * 0.28);

    final metric = fullPath.computeMetrics().first;
    final partial = metric.extractPath(0, metric.length * checkT);

    canvas.drawPath(
      partial,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CheckmarkBadgePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
