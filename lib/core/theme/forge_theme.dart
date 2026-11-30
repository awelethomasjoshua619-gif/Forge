import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// FORGE Visual System: strict black, white and neutral gray.
class ForgeTheme {
  ForgeTheme._();

  static const Color background = Color(0xFF000000);
  static const Color surface = Color(0xFF0C0C0C);
  static const Color surfaceElevated = Color(0xFF161616);
  static const Color surfaceWhite = Color(0xFF0C0C0C);

  static const Color slateDark = Color(0xFF0C0C0C);
  static const Color slateCard = Color(0xFF0C0C0C);
  static const Color slateCardElevated = Color(0xFF161616);
  static const Color slateBorder = Color(0xFF222222);

  // Hairline borders and dividers
  static const Color border = Color(0xFF1E1E1E);
  static const Color borderSubtle = Color(0xFF141414);

  static const Color bronze = Color(0xFFFFFFFF);
  static const Color accentRed = Color(0xFFFFFFFF);
  static const Color accentBlue = Color(0xFFFFFFFF);
  static const Color accentGreen = Color(0xFFE5E5E5);
  static const Color starGold = Color(0xFFFFFFFF);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFD1D1D1);
  static const Color textMuted = Color(0xFF8A8A8A);
  static const Color textWhite = Color(0xFFFFFFFF);
  static const Color textWhiteMuted = Color(0xFFB5B5B5);

  // Chat bubbles
  static const Color bubbleOut = Color(0xFF1E1E1E); // Deep graphite bubble with white text
  static const Color bubbleIn = Color(0xFF111111); // Deep near-black with white text
  static const Color black = Color(0xFF000000);

  static TextStyle brandFont({
    double fontSize = 20,
    FontWeight fontWeight = FontWeight.w800,
    Color? color,
    double letterSpacing = 0.8,
  }) => GoogleFonts.barlowSemiCondensed(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
  );

  static ThemeData darkTheme() {
    final baseFont = GoogleFonts.plusJakartaSansTextTheme();
    final radius = BorderRadius.circular(16);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(
        primary: Colors.white,
        onPrimary: Colors.black,
        secondary: Colors.white,
        onSecondary: Colors.black,
        error: Color(0xFFCCCCCC),
        onError: Colors.black,
        surface: surface,
        onSurface: textPrimary,
        outline: border,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: textPrimary,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: background,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
      ),
      cardTheme: CardThemeData(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: border, width: 0.8),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: border, width: 0.8)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: border, width: 0.8)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: Colors.white, width: 1.2)),
        hintStyle: const TextStyle(color: textMuted, fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
          minimumSize: const Size(double.infinity, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)),
          textStyle: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: border, width: 0.8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)),
          textStyle: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      textTheme: baseFont.copyWith(
        displayLarge: GoogleFonts.plusJakartaSans(color: textPrimary, fontSize: 34, fontWeight: FontWeight.w800),
        headlineLarge: GoogleFonts.plusJakartaSans(color: textPrimary, fontSize: 24, fontWeight: FontWeight.w800),
        headlineSmall: GoogleFonts.plusJakartaSans(color: textPrimary, fontSize: 19, fontWeight: FontWeight.w700),
        titleLarge: GoogleFonts.plusJakartaSans(color: textPrimary, fontSize: 16, fontWeight: FontWeight.w700),
        titleMedium: GoogleFonts.plusJakartaSans(color: textPrimary, fontSize: 15, fontWeight: FontWeight.w600),
        titleSmall: GoogleFonts.plusJakartaSans(color: textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
        bodyLarge: GoogleFonts.plusJakartaSans(color: textPrimary, fontSize: 15, height: 1.4),
        bodyMedium: GoogleFonts.plusJakartaSans(color: textSecondary, fontSize: 13, height: 1.35),
        bodySmall: GoogleFonts.plusJakartaSans(color: textMuted, fontSize: 12),
        labelLarge: GoogleFonts.plusJakartaSans(color: textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
      ),
      dividerTheme: const DividerThemeData(color: borderSubtle, thickness: 0.8, space: 0),
    );
  }

  static ThemeData lightTheme() {
    final baseFont = GoogleFonts.plusJakartaSansTextTheme();
    final radius = BorderRadius.circular(16);
    const lightBg = Color(0xFFFFFFFF); // Pure White Background
    const lightSurface = Color(0xFFFFFFFF);
    const lightSurfaceElevated = Color(0xFFF3F4F6);
    const lightBorder = Color(0xFFE5E7EB);
    const lightTextPrimary = Color(0xFF000000); // 100% Jet Black
    const lightTextSecondary = Color(0xFF4B5563);
    const lightTextMuted = Color(0xFF6B7280);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBg,
      cardColor: lightSurface,
      textTheme: baseFont.apply(bodyColor: lightTextPrimary, displayColor: lightTextPrimary).copyWith(
        bodyMedium: GoogleFonts.plusJakartaSans(color: lightTextSecondary, fontSize: 13, height: 1.35),
      ),
      colorScheme: const ColorScheme.light(
        primary: Colors.black,
        onPrimary: Colors.white,
        secondary: Color(0xFF1E1E1E),
        onSecondary: Colors.white,
        error: Color(0xFFD32F2F),
        onError: Colors.white,
        surface: lightSurface,
        onSurface: lightTextPrimary,
        outline: lightBorder,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: lightBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: lightTextPrimary,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: lightTextPrimary,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: lightBg,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      ),
      cardTheme: CardThemeData(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: lightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: lightBorder, width: 0.8),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightSurfaceElevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: lightBorder, width: 0.8)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: lightBorder, width: 0.8)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: Colors.black, width: 1.2)),
        hintStyle: const TextStyle(color: lightTextMuted, fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)),
          textStyle: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.black,
          side: const BorderSide(color: lightBorder, width: 0.8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)),
          textStyle: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      dividerTheme: const DividerThemeData(color: lightBorder, thickness: 0.8, space: 0),
    );
  }

  static ThemeData light() => lightTheme();
  static ThemeData dark() => darkTheme();
}

/// Dynamic Theme Extension: Adapts colors based on active Light or Dark theme
extension ForgeThemeContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get bg => isDark ? ForgeTheme.background : const Color(0xFFFFFFFF);
  Color get surface => isDark ? ForgeTheme.surface : const Color(0xFFFFFFFF);
  Color get surfaceElevated => isDark ? ForgeTheme.surfaceElevated : const Color(0xFFF3F4F6);
  Color get border => isDark ? ForgeTheme.border : const Color(0xFFE5E7EB);
  Color get textPrimary => isDark ? ForgeTheme.textPrimary : const Color(0xFF000000);
  Color get textSecondary => isDark ? ForgeTheme.textSecondary : const Color(0xFF4B5563);
  Color get textMuted => isDark ? ForgeTheme.textMuted : const Color(0xFF6B7280);
}
