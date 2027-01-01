import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/auth_theme_tokens.dart';

/// Halaman Onboarding 3-langkah MejaKas (selaras 100% dengan template
/// `design/templates/mobile/1-onbording.html` s/d `3-onbording.html`),
/// mendukung Mode Terang & Mode Gelap Navy, precache aset untuk swipe 0ms lag,
/// serta layout responsif dari HP 320px hingga tablet.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onLogin,
    this.onRegister,
  });

  static const String _prefKey = 'mejakas_onboarding_completed_v1';

  final VoidCallback onLogin;
  final VoidCallback? onRegister;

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
      title: 'Kasir Cepat, Struk Langsung Jadi',
      subtitle:
          'Catat pesanan, kelola meja, dan cetak struk pelanggan lebih cepat tanpa antre.',
      imageAsset: 'assets/images/onboarding_slide_1.jpg',
      semanticLabel: 'Maskot MejaKas melayani kasir dan mencetak struk',
    ),
    _OnboardingSlideData(
      title: 'Cuan Tambahan dari Transaksi PPOB',
      subtitle:
          'Jual pulsa, token listrik, dan top-up e-wallet langsung dari satu aplikasi kasir.',
      imageAsset: 'assets/images/onboarding_slide_2.jpg',
      semanticLabel: 'Maskot MejaKas melayani transaksi pulsa dan token PLN',
    ),
    _OnboardingSlideData(
      title: 'Pantau Omzet & Shift Real-Time',
      subtitle:
          'Laporan penjualan harian dan rekap shift kasir otomatis tersusun rapi tanpa selisih.',
      imageAsset: 'assets/images/onboarding_slide_3.jpg',
      semanticLabel:
          'Maskot MejaKas memantau laporan real-time dan rekap shift kasir',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Precache semua aset maskot sekali di awal agar perpindahan slide mulus tanpa jeda.
    if (!_precached) {
      _precached = true;
      for (final slide in _slides) {
        precacheImage(
          ResizeImage(AssetImage(slide.imageAsset), width: 640),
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

  void _goToPage(int index) {
    if (index == _currentPage) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _handlePrimaryAction() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeAndGoLogin();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final isLast = _currentPage == _slides.length - 1;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 360;
    final hPad = isCompact ? 20.0 : 24.0;
    final accentSize = isCompact ? 168.0 : 208.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (p.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: p.surface,
        body: Stack(
          children: [
            // Top-Right Subtle Organic Accent Shape (0.06 di Light, 0.28 di Dark Navy)
            Positioned(
              top: -32,
              right: -32,
              child: IgnorePointer(
                child: CustomPaint(
                  size: Size.square(accentSize),
                  painter: AuthOrganicAccentPainter(
                    color: p.accentShape,
                    opacity: p.isDark ? 0.28 : 0.06,
                  ),
                ),
              ),
            ),

            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top Header: Brand Lockup + Lewati / Siap Mulai + Toggle Dark Navy
                      Padding(
                        padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: _OnboardingBrandLockup(palette: p),
                            ),
                            const SizedBox(width: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: isLast
                                      ? Container(
                                          key: const ValueKey('ready_tag'),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.inputBg,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: p.border.withValues(
                                                alpha: p.isDark ? 0.9 : 0.6,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            'Siap Mulai',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: p.primaryText,
                                            ),
                                          ),
                                        )
                                      : TextButton(
                                          key: const ValueKey(
                                              'onboarding_skip_btn'),
                                          onPressed: _completeAndGoLogin,
                                          style: TextButton.styleFrom(
                                            foregroundColor: p.mutedText,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            shape: const StadiumBorder(),
                                          ),
                                          child: const Text(
                                            'Lewati',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 8),
                                const AuthThemeToggleButton(),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Center Hero PageView (Swipeable 3 Slides)
                      Expanded(
                        child: PageView.builder(
                          controller: _pageController,
                          physics: const BouncingScrollPhysics(),
                          itemCount: _slides.length,
                          onPageChanged: (index) {
                            setState(() => _currentPage = index);
                          },
                          itemBuilder: (context, index) {
                            return _OnboardingSlideView(
                              data: _slides[index],
                              palette: p,
                              horizontalPadding: hPad,
                              floatAnimation: _floatController,
                            );
                          },
                        ),
                      ),

                      // Bottom Footer: 3-Step Indicator + Primary Pill CTA
                      Padding(
                        padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 24),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // 3-Step Pill Indicator (dapat diketuk untuk lompat slide)
                            Semantics(
                              label:
                                  'Langkah ${_currentPage + 1} dari ${_slides.length}',
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: List.generate(_slides.length, (i) {
                                  final active = i == _currentPage;
                                  return GestureDetector(
                                    onTap: () => _goToPage(i),
                                    behavior: HitTestBehavior.opaque,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                        vertical: 8,
                                      ),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 240),
                                        curve: Curves.easeOutCubic,
                                        width: active ? 24 : 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: active
                                              ? p.primaryBtnBg
                                              : p.border,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                            const SizedBox(width: 12),

                            // Primary Pill Button ("Lanjut" / "Masuk Sekarang")
                            Flexible(
                              child: SizedBox(
                                height: 48,
                                child: FilledButton(
                                  key: const ValueKey('onboarding_primary_btn'),
                                  onPressed: _handlePrimaryAction,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: p.primaryBtnBg,
                                    foregroundColor: p.primaryBtnFg,
                                    elevation: 0,
                                    minimumSize: const Size(0, 48),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isCompact ? 18 : 24,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          isLast ? 'Masuk Sekarang' : 'Lanjut',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.1,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 18,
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
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.title,
    required this.subtitle,
    required this.imageAsset,
    required this.semanticLabel,
  });

  final String title;
  final String subtitle;
  final String imageAsset;
  final String semanticLabel;
}

class _OnboardingSlideView extends StatelessWidget {
  const _OnboardingSlideView({
    required this.data,
    required this.palette,
    required this.horizontalPadding,
    required this.floatAnimation,
  });

  final _OnboardingSlideData data;
  final AuthPalette palette;
  final double horizontalPadding;
  final Animation<double> floatAnimation;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isShort = constraints.maxHeight < 460;
        final isNarrow = constraints.maxWidth < 360;
        final heroSize = isShort
            ? (constraints.maxHeight * 0.44).clamp(132.0, 210.0)
            : (isNarrow ? 228.0 : 284.0);

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 12,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 24)
                  .clamp(0.0, double.infinity),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Centered Mascot Illustration (GPU-composited RepaintBoundary)
                Center(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: floatAnimation,
                      builder: (context, child) {
                        final dy =
                            math.sin(floatAnimation.value * math.pi) * 5.0;
                        return Transform.translate(
                          offset: Offset(0, -dy),
                          child: child,
                        );
                      },
                      child: Container(
                        width: heroSize,
                        height: heroSize,
                        padding: palette.isDark
                            ? const EdgeInsets.all(14)
                            : EdgeInsets.zero,
                        decoration: palette.isDark
                            ? BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(
                                  color: palette.border,
                                  width: 1.5,
                                ),
                              )
                            : null,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            palette.isDark ? 18 : 0,
                          ),
                          child: Image.asset(
                            data.imageAsset,
                            fit: BoxFit.contain,
                            cacheWidth: 640,
                            gaplessPlayback: true,
                            filterQuality: FilterQuality.medium,
                            semanticLabel: data.semanticLabel,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.storefront_rounded,
                              size: 88,
                              color: palette.primaryText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: isShort ? 18 : 28),

                // Left-Aligned Copy Block (sesuai template MejaKas Onboarding 1–3)
                Text(
                  data.title,
                  style: TextStyle(
                    fontSize: isNarrow || isShort ? 26 : 32,
                    fontWeight: FontWeight.w700,
                    height: 1.19,
                    letterSpacing: -0.5,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  data.subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: palette.mutedText,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OnboardingBrandLockup extends StatelessWidget {
  const _OnboardingBrandLockup({required this.palette});

  final AuthPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: palette.brandBoxBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'M',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: palette.brandBoxText,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 14,
                height: 2.2,
                decoration: BoxDecoration(
                  color: palette.orangeAccent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            'MejaKas',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: palette.primaryText,
            ),
          ),
        ),
      ],
    );
  }
}
