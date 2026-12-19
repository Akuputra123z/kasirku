import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_checker.dart';

class _Palette {
  static const green = Color(0xFF0E4A3A);
  static const ink = Color(0xFF12241E);
  static const paper = Color(0xFFF6F1E7);
}

/// Splash screen Kasirku: animasi 3 detik + pengecekan autentikasi paralel.
/// Transisi baru terjadi setelah animasi selesai DAN pengecekan auth selesai.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.authChecker,
    this.onCompleted,
    this.homeRoute = '/home',
    this.loginRoute = '/login',
    this.duration = const Duration(seconds: 3),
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
  late final AnimationController _c;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _wordOpacity;
  late final Animation<Offset> _wordSlide;
  late final Animation<double> _bar;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);

    Animation<double> iv(double a, double b, Curve curve) =>
        CurvedAnimation(parent: _c, curve: Interval(a, b, curve: curve));

    _logoOpacity = iv(0.0, 0.25, Curves.easeOut);
    _logoScale = Tween(begin: 0.72, end: 1.0)
        .animate(iv(0.0, 0.4, Curves.easeOutBack));
    _wordOpacity = iv(0.38, 0.68, Curves.easeOut);
    _wordSlide = Tween(begin: const Offset(0, 0.4), end: Offset.zero)
        .animate(iv(0.38, 0.68, Curves.easeOutCubic));
    _bar = iv(0.05, 1.0, Curves.easeInOut);

    _run();
  }

  Future<void> _run() async {
    // Auth check berjalan bersamaan dengan animasi.
    final authFuture = widget.authChecker
        .check()
        .catchError((_) => AuthStatus.unauthenticated);

    try {
      await _c.forward().orCancel;
    } on TickerCanceled {
      return; // widget di-dispose sebelum selesai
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

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _Palette.paper,
        body: SafeArea(
          child: Semantics(
            label: 'Memuat Kasirku',
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (context, _) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Opacity(
                            opacity: _logoOpacity.value.clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: _logoScale.value,
                              child: Container(
                                width: 132,
                                height: 132,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(30),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          _Palette.green.withValues(alpha: 0.24),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(30),
                                  child: Image.asset(
                                    'assets/icon/icon-1024.png',
                                    width: 132,
                                    height: 132,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          FadeTransition(
                            opacity: _wordOpacity,
                            child: SlideTransition(
                              position: _wordSlide,
                              child: const Text(
                                'kasirku',
                                style: TextStyle(
                                  fontSize: 44,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -1.5,
                                  color: _Palette.ink,
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 48),
                  child: AnimatedBuilder(
                    animation: _bar,
                    builder: (context, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 160,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: _bar.value,
                              minHeight: 4,
                              backgroundColor:
                                  _Palette.ink.withValues(alpha: 0.1),
                              valueColor:
                                  const AlwaysStoppedAnimation(_Palette.green),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Menyiapkan kasir…',
                          style: TextStyle(
                            fontSize: 12,
                            color: _Palette.ink.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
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
