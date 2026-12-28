import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Semantic Studio design tokens for ServiceSphere HQ Admin across Light & Dark modes,
/// sharing the same surfaces, borders, and typography as Customer and Partner apps.
class AdminColors {
  final bool isDark;

  const AdminColors({required this.isDark});

  factory AdminColors.of(BuildContext context) {
    return AdminColors(
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
  }

  Color get bg => isDark ? const Color(0xFF0B0E14) : const Color(0xFFF6F8FC);
  Color get surface => isDark ? const Color(0xFF141923) : Colors.white;
  Color get surfaceElevated =>
      isDark ? const Color(0xFF1C2331) : const Color(0xFFF1F5F9);
  Color get border => isDark
      ? Colors.white.withValues(alpha: 0.08)
      : const Color(0xFFE2E8F0);
  Color get borderStrong => isDark
      ? Colors.white.withValues(alpha: 0.16)
      : const Color(0xFFCBD5E1);

  Color get textPrimary =>
      isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
  Color get textSecondary =>
      isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
  Color get textMuted =>
      isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

  Color get primary =>
      isDark ? const Color(0xFF60A5FA) : const Color(0xFF1E3A8A);
  Color get accentBlue =>
      isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
  Color get indigo =>
      isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
  Color get teal =>
      isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488);
  Color get emerald =>
      isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
  Color get amber =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
  Color get red =>
      isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
}

class AppTheme {
  static const Color kPrimaryColor = Color(0xFF1E3A8A);
  static const Color kAccentIndigo = Color(0xFF4F46E5);

  static ThemeData get lightTheme => buildLight(ThemeData.light().textTheme);
  static ThemeData get darkTheme => buildDark(ThemeData.dark().textTheme);

  static ThemeData buildLight(TextTheme base) {
    const c = AdminColors(isDark: false);
    final radius = BorderRadius.circular(14);
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base).apply(
      bodyColor: c.textPrimary,
      displayColor: c.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme(
        brightness: Brightness.light,
        primary: kPrimaryColor,
        onPrimary: Colors.white,
        secondary: kAccentIndigo,
        onSecondary: Colors.white,
        error: c.red,
        onError: Colors.white,
        surface: c.surface,
        onSurface: c.textPrimary,
        outline: c.borderStrong,
        primaryContainer: kPrimaryColor.withValues(alpha: 0.12),
        onPrimaryContainer: kPrimaryColor,
      ),
      textTheme: textTheme,
      scaffoldBackgroundColor: c.bg,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: c.surface,
        foregroundColor: c.textPrimary,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: c.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: c.surface,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: c.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: kPrimaryColor, width: 1.8),
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(color: c.textSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 22),
          backgroundColor: kPrimaryColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(borderRadius: radius),
          side: BorderSide(color: c.borderStrong),
          foregroundColor: c.textPrimary,
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    );
  }

  static ThemeData buildDark(TextTheme base) {
    const c = AdminColors(isDark: true);
    final light = buildLight(base);
    final radius = BorderRadius.circular(14);
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base).apply(
      bodyColor: c.textPrimary,
      displayColor: c.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme(
        brightness: Brightness.dark,
        primary: const Color(0xFF60A5FA),
        onPrimary: const Color(0xFF0B0E14),
        secondary: c.indigo,
        onSecondary: Colors.white,
        error: c.red,
        onError: Colors.white,
        surface: c.surface,
        onSurface: c.textPrimary,
        outline: c.borderStrong,
        primaryContainer: const Color(0xFF60A5FA).withValues(alpha: 0.16),
        onPrimaryContainer: const Color(0xFF93C5FD),
      ),
      textTheme: textTheme,
      scaffoldBackgroundColor: c.bg,
      appBarTheme: light.appBarTheme.copyWith(
        backgroundColor: c.surface,
        foregroundColor: c.textPrimary,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: c.textPrimary,
        ),
      ),
      cardTheme: light.cardTheme.copyWith(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: c.border),
        ),
      ),
      inputDecorationTheme: light.inputDecorationTheme.copyWith(
        fillColor: c.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: Color(0xFF60A5FA), width: 1.8),
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(color: c.textSecondary),
      ),
      elevatedButtonTheme: light.elevatedButtonTheme,
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(borderRadius: radius),
          side: BorderSide(color: c.borderStrong),
          foregroundColor: c.textPrimary,
        ),
      ),
      listTileTheme: light.listTileTheme,
    );
  }
}
