import 'package:flutter/material.dart';

/// Design tokens & tema terpusat untuk Mejakas Mobile.
abstract final class AppColors {
  static const brandName = 'Mejakas';

  // Official Mejakas brand palette (disinkronkan dengan logo & splash screen)
  static const navy = Color(0xFF1B1F3B);
  static const ink = Color(0xFF1E1B4B);
  static const amber = Color(0xFFF5B83D);
  static const amberDeep = Color(0xFFD99B26);
  static const paper = Color(0xFFFBFAF7);

  // Token aksen utama (dipakai oleh tombol utama, badge, dan tab aktif)
  static const orange = navy;
  static const orangeHover = ink;
  static const orangeSoft = Color(0xFFFFF8E7);
  static const orangeBorder = Color(0xFFF5D88E);
  static const border = Color(0xFFEAEAEA);
  static const green = Color(0xFF059669);
  static const greenSoft = Color(0xFFE8F8EE);
  static const headerTop = navy;
  static const headerBottom = Color(0xFF131730);

  static const slate900 = Color(0xFF0F172A);
  static const slate800 = Color(0xFF1E293B);
  static const slate700 = Color(0xFF334155);
  static const slate600 = Color(0xFF475569);
  static const slate500 = Color(0xFF64748B);
  static const slate400 = Color(0xFF94A3B8);
  static const slate300 = Color(0xFFCBD5E1);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate100 = Color(0xFFF1F5F9);
  static const slate50 = Color(0xFFF8FAFC);

  static const success = Color(0xFF059669);
  static const danger = Color(0xFFDC2626);

  // MejaKas Dark Navy Mode tokens
  static const darkCanvas = Color(0xFF0E152E);
  static const darkSurface = Color(0xFF162044);
  static const darkSurfaceHigh = Color(0xFF1F2D5C);
  static const darkBorder = Color(0xFF2B3A6E);
  static const darkText = Color(0xFFF8FAFC);
  static const darkMuted = Color(0xFF9BA6C4);
}

abstract final class AppTheme {
  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'PlusJakartaSans',
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.navy,
        primary: AppColors.navy,
        secondary: AppColors.amber,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: Colors.white,
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.slate900,
        elevation: 0,
        scrolledUnderElevation: 0.5,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.orange,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.orange.withValues(alpha: 0.55),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(
          color: AppColors.slate400,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.slate200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.slate200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.orange, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
      ),
    );
  }

  static ThemeData get darkNavy {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'PlusJakartaSans',
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.navy,
        primary: Colors.white,
        onPrimary: const Color(0xFF131A38),
        secondary: AppColors.amber,
        surface: AppColors.darkSurface,
        onSurface: AppColors.darkText,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: AppColors.darkCanvas,
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkCanvas,
        foregroundColor: AppColors.darkText,
        elevation: 0,
        scrolledUnderElevation: 0.5,
      ),
      cardColor: AppColors.darkSurface,
      dividerColor: AppColors.darkBorder,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF131A38),
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.45),
          disabledForegroundColor: const Color(0xFF131A38),
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurface,
        hintStyle: const TextStyle(
          color: AppColors.darkMuted,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.amber, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFFCA5A5)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFFCA5A5), width: 1.5),
        ),
      ),
    );
  }
}
