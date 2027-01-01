import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';

/// Token warna adaptif untuk seluruh halaman Auth MejaKas:
/// - Mode Terang: Permukaan Putih Bersih (#FFFFFF) + Aksen Navy (#131A38)
/// - Mode Gelap Navy: Permukaan Deep Navy (#0E152E) + Kartu Elevated Navy (#162044)
class AuthPalette {
  final bool isDark;
  final Color surface;
  final Color inputBg;
  final Color border;
  final Color accentShape;
  final Color brandBoxBg;
  final Color brandBoxText;
  final Color orangeAccent;
  final Color primaryText;
  final Color mutedText;
  final Color primaryBtnBg;
  final Color primaryBtnFg;
  final Color googleBtnBg;
  final Color googleBtnBorder;
  final Color successText;
  final Color danger;

  const AuthPalette._({
    required this.isDark,
    required this.surface,
    required this.inputBg,
    required this.border,
    required this.accentShape,
    required this.brandBoxBg,
    required this.brandBoxText,
    required this.orangeAccent,
    required this.primaryText,
    required this.mutedText,
    required this.primaryBtnBg,
    required this.primaryBtnFg,
    required this.googleBtnBg,
    required this.googleBtnBorder,
    required this.successText,
    required this.danger,
  });

  factory AuthPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const AuthPalette._(
        isDark: true,
        surface: Color(0xFF0E152E),
        inputBg: Color(0xFF162044),
        border: Color(0xFF2B3A6E),
        accentShape: Color(0xFF1F2D5C),
        brandBoxBg: Color(0xFFFFFFFF),
        brandBoxText: Color(0xFF131A38),
        orangeAccent: Color(0xFFFE932C),
        primaryText: Color(0xFFF8FAFC),
        mutedText: Color(0xFF9BA6C4),
        primaryBtnBg: Color(0xFFFFFFFF),
        primaryBtnFg: Color(0xFF131A38),
        googleBtnBg: Color(0xFF162044),
        googleBtnBorder: Color(0xFF2B3A6E),
        successText: Color(0xFF34D399),
        danger: Color(0xFFFCA5A5),
      );
    }

    return const AuthPalette._(
      isDark: false,
      surface: Color(0xFFFFFFFF),
      inputBg: Color(0xFFF2F4EE),
      border: Color(0xFFC0C9BE),
      accentShape: Color(0xFF131A38),
      brandBoxBg: Color(0xFF131A38),
      brandBoxText: Color(0xFFFFFFFF),
      orangeAccent: Color(0xFFFE932C),
      primaryText: Color(0xFF131A38),
      mutedText: Color(0xFF404941),
      primaryBtnBg: Color(0xFF131A38),
      primaryBtnFg: Color(0xFFFFFFFF),
      googleBtnBg: Color(0xFFFFFFFF),
      googleBtnBorder: Color(0xFFC0C9BE),
      successText: Color(0xFF003B1B),
      danger: Color(0xFFBA1A1A),
    );
  }
}

/// Tombol ringkas 1-ketuk untuk ganti Mode Terang <-> Mode Gelap Navy.
class AuthThemeToggleButton extends StatelessWidget {
  const AuthThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThemeProvider?>();
    if (provider == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark
          ? const Color(0xFF162044).withValues(alpha: 0.9)
          : Colors.white.withValues(alpha: 0.92),
      shape: CircleBorder(
        side: BorderSide(
          color: isDark
              ? const Color(0xFF2B3A6E)
              : const Color(0xFFC0C9BE).withValues(alpha: 0.7),
        ),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: provider.toggleTheme,
        child: Tooltip(
          message: isDark ? 'Ganti ke Mode Terang' : 'Ganti ke Mode Gelap Navy',
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              size: 18,
              color: isDark
                  ? const Color(0xFFF5B83D)
                  : const Color(0xFF131A38),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bentuk organik Navy MejaKas di pojok kanan atas (adaptif Terang & Gelap Navy).
class AuthOrganicAccentPainter extends CustomPainter {
  const AuthOrganicAccentPainter({
    required this.color,
    this.opacity = 0.95,
  });

  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 220.0;
    final sy = size.height / 220.0;

    final path = Path()
      ..moveTo(110 * sx, 0)
      ..lineTo(220 * sx, 0)
      ..lineTo(220 * sx, 145 * sy)
      ..cubicTo(192 * sx, 140 * sy, 175 * sx, 112 * sy, 152 * sx, 128 * sy)
      ..cubicTo(128 * sx, 145 * sy, 104 * sx, 176 * sy, 76 * sx, 156 * sy)
      ..cubicTo(48 * sx, 136 * sy, 86 * sx, 78 * sy, 96 * sx, 48 * sy)
      ..cubicTo(104 * sx, 24 * sy, 102 * sx, 10 * sy, 110 * sx, 0)
      ..close();

    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant AuthOrganicAccentPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.opacity != opacity;
}
