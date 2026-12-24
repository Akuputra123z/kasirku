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

  static const _slides = <_OnboardingSlideData>[
    _OnboardingSlideData(
      badge: 'KASIR MODERN UMKM',
      title: 'Kasir Cepat,\nStruk Langsung Jadi',
      subtitle:
          'Catat pesanan dalam hitungan detik, cetak struk thermal Bluetooth, atau kirim struk PDF langsung ke WhatsApp pelanggan.',
      accent: AppColors.navy,
      kind: _SlideVisualKind.pos,
    ),
    _OnboardingSlideData(
      badge: 'PULSA, TOKEN PLN & E-WALLET',
      title: 'Cuan Tambahan\ndari Transaksi PPOB',
      subtitle:
          'Jual token listrik, pulsa, dan top-up e-wallet dari satu aplikasi. Harga jual otomatis dibulatkan rapi tanpa ribet uang receh.',
      accent: AppColors.amberDeep,
      kind: _SlideVisualKind.ppob,
    ),
    _OnboardingSlideData(
      badge: 'LAPORAN & KONTROL TOKO',
      title: 'Pantau Omzet &\nShift Real-Time',
      subtitle:
          'Grafik penjualan harian, kontrol stok otomatis, hingga manajemen kasir dan banyak cabang langsung dari genggaman Anda.',
      accent: AppColors.green,
      kind: _SlideVisualKind.analytics,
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
        backgroundColor: AppColors.paper,
        body: SafeArea(
          child: Column(
            children: [
              // Top bar: brand logo + Skip button
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Row(
                  children: [
                    _BrandMark(),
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
                    final slide = _slides[index];
                    return _OnboardingSlideView(
                      data: slide,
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

enum _SlideVisualKind { pos, ppob, analytics }

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.kind,
  });

  final String badge;
  final String title;
  final String subtitle;
  final Color accent;
  final _SlideVisualKind kind;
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

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: compact ? 8 : 14),
                SizedBox(
                  height: compact ? 230 : 285,
                  width: double.infinity,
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
                    child: switch (data.kind) {
                      _SlideVisualKind.pos => const _PosPreviewIllustration(),
                      _SlideVisualKind.ppob => const _PpobPreviewIllustration(),
                      _SlideVisualKind.analytics =>
                        const _AnalyticsPreviewIllustration(),
                    },
                  ),
                ),
                SizedBox(height: compact ? 16 : 26),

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

/// Slide 1 visual: Modern POS Receipt Card + Bluetooth & WhatsApp PDF chips.
class _PosPreviewIllustration extends StatelessWidget {
  const _PosPreviewIllustration();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Soft ambient glow circle
        Container(
          width: 230,
          height: 230,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                AppColors.amber.withValues(alpha: 0.22),
                AppColors.amber.withValues(alpha: 0.0),
              ],
            ),
          ),
        ),

        // Main POS order card
        Container(
          width: 282,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.slate200),
            boxShadow: [
              BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.08),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.navy.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      size: 18,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Struk #MK-1042',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'QRIS • Baru saja',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.slate500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.greenSoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      'LUNAS',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const _MiniLineItem(name: '2x Kopi Susu Aren', price: 'Rp 36.000'),
              const SizedBox(height: 6),
              const _MiniLineItem(name: '1x Roti Bakar Keju', price: 'Rp 18.000'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, color: AppColors.slate100),
              ),
              const Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total Bayar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.slate500,
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Rp 54.000',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Floating chip: Bluetooth Print
        Positioned(
          top: 12,
          right: 12,
          child: _FloatingPillBadge(
            icon: Icons.bluetooth_connected_rounded,
            iconColor: AppColors.navy,
            label: 'Cetak 58mm',
          ),
        ),

        // Floating chip: WhatsApp PDF
        Positioned(
          bottom: 12,
          left: 10,
          child: _FloatingPillBadge(
            icon: Icons.picture_as_pdf_rounded,
            iconColor: AppColors.green,
            label: 'Kirim PDF WA',
          ),
        ),
      ],
    );
  }
}

/// Slide 2 visual: Dark Navy Dompet PPOB Card + Auto-Rounding Profit badge.
class _PpobPreviewIllustration extends StatelessWidget {
  const _PpobPreviewIllustration();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 230,
          height: 230,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                AppColors.navy.withValues(alpha: 0.14),
                AppColors.navy.withValues(alpha: 0.0),
              ],
            ),
          ),
        ),

        // Dark wallet card
        Container(
          width: 282,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navy, AppColors.headerBottom],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.24),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Dompet PPOB Toko',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.amber.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      'AKTIF',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.amber,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Rp 1.250.000',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  _MiniPpobTile(
                    icon: Icons.bolt_rounded,
                    label: 'PLN',
                    color: AppColors.amber,
                  ),
                  _MiniPpobTile(
                    icon: Icons.phone_android_rounded,
                    label: 'Pulsa',
                    color: Color(0xFF60A5FA),
                  ),
                  _MiniPpobTile(
                    icon: Icons.wifi_rounded,
                    label: 'Data',
                    color: Color(0xFF34D399),
                  ),
                  _MiniPpobTile(
                    icon: Icons.account_balance_wallet_rounded,
                    label: 'E-Wallet',
                    color: Color(0xFFC084FC),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Floating chip: Auto-rounding profit
        Positioned(
          bottom: 10,
          right: 8,
          child: _FloatingPillBadge(
            icon: Icons.trending_up_rounded,
            iconColor: AppColors.green,
            label: 'Auto-Bulat Rp 500 • Untung Rapi',
          ),
        ),
      ],
    );
  }
}

/// Slide 3 visual: Analytics card with smooth sparkline + Multi-Toko badge.
class _AnalyticsPreviewIllustration extends StatelessWidget {
  const _AnalyticsPreviewIllustration();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 230,
          height: 230,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                AppColors.green.withValues(alpha: 0.16),
                AppColors.green.withValues(alpha: 0.0),
              ],
            ),
          ),
        ),

        Container(
          width: 282,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.slate200),
            boxShadow: [
              BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.08),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Omzet Hari Ini',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.slate500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.greenSoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      '+18,4%',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Rp 3.840.000',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 52,
                width: double.infinity,
                child: CustomPaint(painter: _MiniSparklinePainter()),
              ),
              const SizedBox(height: 8),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '09:00',
                    style: TextStyle(fontSize: 10.5, color: AppColors.slate400),
                  ),
                  Text(
                    '13:00',
                    style: TextStyle(fontSize: 10.5, color: AppColors.slate400),
                  ),
                  Text(
                    '17:00',
                    style: TextStyle(fontSize: 10.5, color: AppColors.slate400),
                  ),
                  Text(
                    '21:00',
                    style: TextStyle(fontSize: 10.5, color: AppColors.slate400),
                  ),
                ],
              ),
            ],
          ),
        ),

        Positioned(
          top: 12,
          left: 12,
          child: _FloatingPillBadge(
            icon: Icons.storefront_rounded,
            iconColor: AppColors.navy,
            label: 'Multi-Toko & Shift',
          ),
        ),
      ],
    );
  }
}

class _MiniLineItem extends StatelessWidget {
  const _MiniLineItem({required this.name, required this.price});

  final String name;
  final String price;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: AppColors.slate700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          price,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
      ],
    );
  }
}

class _MiniPpobTile extends StatelessWidget {
  const _MiniPpobTile({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }
}

class _FloatingPillBadge extends StatelessWidget {
  const _FloatingPillBadge({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.slate200),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.1),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: iconColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniSparklinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final points = <Offset>[
      Offset(0, size.height * 0.78),
      Offset(size.width * 0.18, size.height * 0.62),
      Offset(size.width * 0.36, size.height * 0.68),
      Offset(size.width * 0.56, size.height * 0.34),
      Offset(size.width * 0.76, size.height * 0.42),
      Offset(size.width, size.height * 0.12),
    ];

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.amber.withValues(alpha: 0.35),
          AppColors.amber.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = AppColors.navy
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, linePaint);

    // Highlight last data point
    final last = points.last;
    canvas.drawCircle(last, 5.5, Paint()..color = AppColors.amber);
    canvas.drawCircle(last, 3.0, Paint()..color = AppColors.navy);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
