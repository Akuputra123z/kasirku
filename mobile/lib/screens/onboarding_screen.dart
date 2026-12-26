import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';

/// Halaman Onboarding ("Let's Get Started") modern untuk pengguna baru MejaKas.
/// Hanya tampil sekali saat instalasi pertama (first-launch only) agar kasir
/// yang sudah terbiasa tidak terhambat saat login harian.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onLogin,
    required this.onRegister,
  });

  static const String _prefKey = 'mejakas_onboarding_completed_v1';

  final VoidCallback onLogin;
  final VoidCallback onRegister;

  static Future<bool> hasCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_prefKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, true);
    } catch (_) {
      // Abaikan jika storage tidak tersedia (mis. di environment test).
    }
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _floatController;
  int _currentPage = 0;
  bool _precached = false;

  static const _slides = <_OnboardingSlideData>[
    _OnboardingSlideData(
      badge: 'KASIR MODERN UMKM',
      title: 'Kasir Cepat,\nStruk Langsung Jadi',
      subtitle:
          'Catat pesanan dalam hitungan detik, cetak struk thermal Bluetooth, atau kirim struk PDF langsung ke WhatsApp pelanggan.',
      imageAsset: 'assets/images/onboarding_slide_1.jpg',
    ),
    _OnboardingSlideData(
      badge: 'PULSA, TOKEN PLN & E-WALLET',
      title: 'Cuan Tambahan\ndari Transaksi PPOB',
      subtitle:
          'Jual token listrik, pulsa, dan top-up e-wallet dari satu aplikasi. Harga jual otomatis dibulatkan rapi tanpa ribet uang receh.',
      imageAsset: 'assets/images/onboarding_slide_2.jpg',
    ),
    _OnboardingSlideData(
      badge: 'LAPORAN & KONTROL TOKO',
      title: 'Pantau Omzet &\nShift Real-Time',
      subtitle:
          'Grafik penjualan harian, kontrol stok otomatis, hingga manajemen kasir dan banyak cabang langsung dari genggaman Anda.',
      imageAsset: 'assets/images/onboarding_slide_3.jpg',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Precache semua aset maskot sekali di awal agar swipe antar slide 0ms lag.
    if (!_precached) {
      _precached = true;
      for (final slide in _slides) {
        precacheImage(
          AssetImage(slide.imageAsset),
          context,
          onError: (_, __) {},
        );
      }
    }

    if (MediaQuery.disableAnimationsOf(context)) {
      _floatController.stop();
      _floatController.value = 0.0;
    } else if (!_floatController.isAnimating) {
      _floatController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  void _completeAndGoLogin() {
    OnboardingScreen.markCompleted();
    widget.onLogin();
  }

  void _completeAndGoRegister() {
    OnboardingScreen.markCompleted();
    widget.onRegister();
  }

  void _nextPage() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeAndGoRegister();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _slides.length - 1;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              // Top bar: brand logo + Skip button
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Row(
                  children: [
                    const _BrandMark(),
                    const Spacer(),
                    AnimatedOpacity(
                      opacity: isLast ? 0 : 1,
                      duration: const Duration(milliseconds: 220),
                      child: IgnorePointer(
                        ignoring: isLast,
                        child: TextButton(
                          onPressed: _completeAndGoLogin,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.slate600,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'Lewati',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Main PageView
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (index) {
                    setState(() => _currentPage = index);
                  },
                  itemBuilder: (context, index) {
                    return _OnboardingSlideView(
                      data: _slides[index],
                      floatAnimation: _floatController,
                    );
                  },
                ),
              ),

              // Bottom dock: expanding pill indicators + CTAs
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Animated pill page indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_slides.length, (i) {
                        final active = i == _currentPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 7,
                          width: active ? 28 : 7,
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.navy
                                : AppColors.slate300,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 22),

                    // Primary CTA
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        onPressed: _nextPage,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isLast ? 'Mulai Sekarang' : 'Lanjut',
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isLast
                                  ? Icons.rocket_launch_rounded
                                  : Icons.arrow_forward_rounded,
                              size: 18,
                              color: AppColors.amber,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Secondary CTA (direct login)
                    SizedBox(
                      height: 42,
                      child: TextButton(
                        key: const ValueKey('onboarding_login_btn'),
                        onPressed: _completeAndGoLogin,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.slate600,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: RichText(
                          text: const TextSpan(
                            style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 13.5,
                              color: AppColors.slate600,
                            ),
                            children: [
                              TextSpan(text: 'Sudah punya akun? '),
                              TextSpan(
                                text: 'Masuk',
                                style: TextStyle(
                                  color: AppColors.navy,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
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
    );
  }
}

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.imageAsset,
  });

  final String badge;
  final String title;
  final String subtitle;
  final String imageAsset;
}

class _OnboardingSlideView extends StatelessWidget {
  const _OnboardingSlideView({
    required this.data,
    required this.floatAnimation,
  });

  final _OnboardingSlideData data;
  final Animation<double> floatAnimation;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 480;
        final heroSize = compact ? 210.0 : 272.0;

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: compact ? 6 : 12),
                SizedBox(
                  height: heroSize,
                  width: heroSize,
                  child: AnimatedBuilder(
                    animation: floatAnimation,
                    builder: (context, child) {
                      final dy =
                          math.sin(floatAnimation.value * math.pi) * 6.0;
                      return Transform.translate(
                        offset: Offset(0, -dy),
                        child: child,
                      );
                    },
                    child: Image.asset(
                      data.imageAsset,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                      semanticLabel: data.title.replaceAll('\n', ' '),
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.storefront_rounded,
                        size: 96,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: compact ? 16 : 24),

                // Eyebrow badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orangeSoft,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: AppColors.orangeBorder),
                  ),
                  child: Text(
                    data.badge,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Headline
                Text(
                  data.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: compact ? 24 : 28,
                    fontWeight: FontWeight.w800,
                    height: 1.18,
                    letterSpacing: -0.7,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 12),

                // Subtitle
                Text(
                  data.subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.55,
                    color: AppColors.slate600,
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Text(
                'M',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  height: 1,
                ),
              ),
              Positioned(
                bottom: 5,
                child: Container(
                  width: 14,
                  height: 2.5,
                  decoration: BoxDecoration(
                    color: AppColors.amber,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 9),
        const Text(
          'mejakas',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
            color: AppColors.ink,
          ),
        ),
      ],
    );
  }
}
