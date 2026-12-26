import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_checker.dart';

const _navy = Color(0xFF1B1F3B);
const _amber = Color(0xFFF5B83D);
const _ink = Color(0xFF1E1B4B);
const _bg = Color(0xFFFBFAF7);

const _wordStyle = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontWeight: FontWeight.w800,
  fontSize: 42,
  letterSpacing: -1.68,
  height: 1.3,
  color: _ink,
);

/// Splash Mejakas (animasi versi A dari template.dart):
/// ikon masuk, "M" tergambar, bilah kuning terbentang,
/// lalu ikon bergeser ke kiri dan tulisan "mejakas" tertarik keluar.
/// Pengecekan autentikasi berjalan paralel di belakang animasi.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.authChecker,
    this.onCompleted,
    this.homeRoute = '/home',
    this.loginRoute = '/login',
    this.duration = const Duration(milliseconds: 3200),
  });

  final AuthChecker authChecker;
  final ValueChanged<AuthStatus>? onCompleted;
  final String homeRoute;
  final String loginRoute;
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _totalSec = 3.2;

  late final AnimationController _c;
  late final Animation<double> _tile;
  late final Animation<double> _draw;
  late final Animation<double> _bar;
  late final Animation<double> _slide;
  late final Animation<double> _out;
  bool _started = false;

  Animation<double> _seg(double startSec, double endSec, Curve curve) =>
      CurvedAnimation(
        parent: _c,
        curve: Interval(startSec / _totalSec, endSec / _totalSec, curve: curve),
      );

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);

    _tile = _seg(0.00, 0.45, Curves.easeOutExpo);
    _draw = _seg(0.25, 0.85, Curves.easeInOutCubic);
    _bar = _seg(0.65, 1.05, Curves.easeInOutCubic);
    _slide = _seg(1.25, 1.95, Curves.easeInOutExpo);
    _out = _seg(2.70, 3.20, Curves.easeOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run(skipAnimation: MediaQuery.of(context).disableAnimations);
  }

  Future<void> _run({required bool skipAnimation}) async {
    final authFuture = widget.authChecker
        .check()
        .timeout(
          const Duration(seconds: 6),
          onTimeout: () => AuthStatus.unauthenticated,
        )
        .catchError((_) => AuthStatus.unauthenticated);

    if (!skipAnimation) {
      try {
        await _c.forward().orCancel;
      } on TickerCanceled {
        return;
      }
    }

    final status = await authFuture;
    if (!mounted) return;

    if (widget.onCompleted != null) {
      widget.onCompleted!(status);
      return;
    }

    Navigator.of(context).pushReplacementNamed(
      status == AuthStatus.authenticated ? widget.homeRoute : widget.loginRoute,
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _wordWidth() {
    final tp = TextPainter(
      text: const TextSpan(text: 'mejakas', style: _wordStyle),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
    )..layout();
    return tp.width;
  }

  @override
  Widget build(BuildContext context) {
    final w = _wordWidth();
    const gap = 14.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _bg,
        body: Semantics(
          label: 'Memuat Mejakas',
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final slide = _slide.value;
              final tile = _tile.value;
              final iconDx = lerpDouble((w + gap) / 2, 0, slide)!;

              final icon = Transform.translate(
                offset: Offset(iconDx, 0),
                child: Opacity(
                  opacity: tile.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: lerpDouble(0.9, 1.0, tile)!,
                    child: CustomPaint(
                      size: const Size(72, 72),
                      painter: _MejakasIconPainter(
                        m: _draw.value,
                        bar: _bar.value,
                      ),
                    ),
                  ),
                ),
              );

              final word = ClipRect(
                child: SizedBox(
                  width: w,
                  child: OverflowBox(
                    alignment: Alignment.centerLeft,
                    minWidth: 0,
                    maxWidth: double.infinity,
                    child: Transform.translate(
                      offset: Offset(-1.1 * w * (1 - slide), 0),
                      child: const Text(
                        'mejakas',
                        softWrap: false,
                        textScaler: TextScaler.noScaling,
                        style: _wordStyle,
                      ),
                    ),
                  ),
                ),
              );

              return Opacity(
                opacity: (1 - (_out.value * 0.65)).clamp(0.35, 1.0),
                child: ColoredBox(
                  color: _bg,
                  child: Center(
                    // textDirection rtl: tulisan dilukis dulu, ikon di atasnya
                    // sehingga tulisan tampak tertarik keluar dari balik ikon.
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      textDirection: TextDirection.rtl,
                      children: [word, const SizedBox(width: gap), icon],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MejakasIconPainter extends CustomPainter {
  _MejakasIconPainter({required this.m, required this.bar});

  final double m; // 0..1 progres gambar huruf M
  final double bar; // 0..1 progres bilah kuning

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 120, 120),
        const Radius.circular(30),
      ),
      Paint()..color = _navy,
    );

    final path = Path()
      ..moveTo(30, 80)
      ..lineTo(30, 38)
      ..lineTo(60, 66)
      ..lineTo(90, 38)
      ..lineTo(90, 80);
    final metric = path.computeMetrics().first;
    if (m > 0) {
      canvas.drawPath(
        metric.extractPath(0, metric.length * m),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white,
      );
    }

    if (bar > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(22, 94, 76 * bar, 9),
          const Radius.circular(4.5),
        ),
        Paint()..color = _amber,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MejakasIconPainter old) =>
      old.m != m || old.bar != bar;
}
