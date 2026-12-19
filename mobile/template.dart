// lib/mejakas_splash.dart
//
// Splash MejaKas (animasi versi A): ikon masuk, "M" tergambar, bilah kuning
// terbentang, lalu ikon bergeser dan tulisan "mejakas" tertarik keluar.
// Total 3,2 detik, main sekali, lalu memanggil onFinished.
//
// 1) Taruh font Sora ExtraBold (Sora-ExtraBold.ttf) di assets/fonts/ lalu daftarkan di pubspec.yaml:
//
//    flutter:
//      fonts:
//        - family: Sora
//          fonts:
//            - asset: assets/fonts/Sora-ExtraBold.ttf
//              weight: 800
//
// 2) Pakai di main.dart (contoh di bagian paling bawah file ini).

import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';

const _navy = Color(0xFF1B1F3B);
const _amber = Color(0xFFF5B83D);
const _ink = Color(0xFF1E1B4B);
const _bg = Color(0xFFFBFAF7);

const _wordStyle = TextStyle(
  fontFamily: 'Sora',
  fontWeight: FontWeight.w800,
  fontSize: 42,
  letterSpacing: -1.68, // -0.04em
  height: 1.3,
  color: _ink,
);

class MejakasSplash extends StatefulWidget {
  const MejakasSplash({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<MejakasSplash> createState() => _MejakasSplashState();
}

class _MejakasSplashState extends State<MejakasSplash>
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
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onFinished();
      });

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
    // Pengguna yang mematikan animasi di perangkat: lewati splash.
    if (MediaQuery.of(context).disableAnimations) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onFinished());
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Lebar tulisan diukur supaya jarak geser ikon selalu pas.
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

    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final slide = _slide.value;
        final tile = _tile.value;
        final iconDx = lerpDouble((w + gap) / 2, 0, slide)!;

        final icon = Transform.translate(
          offset: Offset(iconDx, 0),
          child: Opacity(
            opacity: tile,
            child: Transform.scale(
              scale: lerpDouble(0.9, 1.0, tile)!,
              child: CustomPaint(
                size: const Size(72, 72),
                painter: _IconPainter(m: _draw.value, bar: _bar.value),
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
          opacity: 1 - _out.value,
          child: ColoredBox(
            color: _bg,
            child: Center(
              // textDirection rtl hanya membalik urutan tata letak/lukis:
              // tulisan dilukis lebih dulu, ikon di atasnya (tulisan "keluar dari balik ikon").
              child: Row(
                mainAxisSize: MainAxisSize.min,
                textDirection: TextDirection.rtl,
                children: [word, const SizedBox(width: gap), icon],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter({required this.m, required this.bar});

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
  bool shouldRepaint(covariant _IconPainter old) =>
      old.m != m || old.bar != bar;
}

// ---------------------------------------------------------------------------
// Contoh pemakaian di main.dart
// ---------------------------------------------------------------------------
//
// void main() => runApp(const MyApp());
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//   @override
//   Widget build(BuildContext context) =>
//       const MaterialApp(home: RootGate());
// }
//
// class RootGate extends StatefulWidget {
//   const RootGate({super.key});
//   @override
//   State<RootGate> createState() => _RootGateState();
// }
//
// class _RootGateState extends State<RootGate> {
//   bool _splashDone = false;
//   @override
//   Widget build(BuildContext context) {
//     return Stack(children: [
//       const HomePage(), // halaman utama / login kamu
//       if (!_splashDone)
//         MejakasSplash(onFinished: () => setState(() => _splashDone = true)),
//     ]);
//   }
// }