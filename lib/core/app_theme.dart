import 'package:flutter/material.dart';

/// Global design system based on `ui_theme_design_system_guide.md`:
/// Modern Soft-EdTech / Pastel-Vibrant Bento UI.
class AppTheme {
  // Backgrounds & Surfaces
  static const Color canvasBg = Color(0xFFF8FAFC);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF1F5F9);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color borderHero = Color(0xFFC7D2FE);
  static const Color searchActiveBorder = Color(0xFF10B981);

  // Typography
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textHint = Color(0xFF94A3B8);

  // Brand Colors & Gradients
  static const Color primaryNavy = Color(0xFF2563EB);
  static const Color primaryBlue = Color(0xFF3B82F6);
  static const Color primaryIndigo = Color(0xFF6366F1);
  static const Color primaryTeal = Color(0xFF14B8A6);
  static const Color primaryEmerald = Color(0xFF10B981);

  static const LinearGradient tealEmeraldGradient = LinearGradient(
    colors: [Color(0xFF14B8A6), Color(0xFF10B981)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient blueIndigoGradient = LinearGradient(
    colors: [Color(0xFF3B82F6), Color(0xFF6366F1)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroBannerGradient = LinearGradient(
    colors: [Color(0xFFEEF2FF), Color(0xFFF5F3FF)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient primaryBlueGradient = LinearGradient(
    colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  // Shadows
  static const BoxShadow softCardShadow = BoxShadow(
    color: Color(0x0A0F172A),
    blurRadius: 12,
    offset: Offset(0, 4),
  );

  static const BoxShadow tealGlowShadow = BoxShadow(
    color: Color(0x4714B8A6),
    blurRadius: 10,
    offset: Offset(0, 4),
  );

  static const BoxShadow blueGlowShadow = BoxShadow(
    color: Color(0x3D3B82F6),
    blurRadius: 10,
    offset: Offset(0, 4),
  );

  // Pastel Paired Accent Colors
  static const Color blueIcon = Color(0xFF2563EB);
  static const Color blueBg = Color(0xFFDBEAFE);
  static const Color blueBorder = Color(0xFFBFDBFE);

  static const Color purpleIcon = Color(0xFF7C3AED);
  static const Color purpleBg = Color(0xFFEDE9FE);
  static const Color purpleBorder = Color(0xFFDDD6FE);

  static const Color emeraldIcon = Color(0xFF059669);
  static const Color emeraldBg = Color(0xFFD1FAE5);
  static const Color emeraldBorder = Color(0xFFA7F3D0);

  static const Color amberIcon = Color(0xFFD97706);
  static const Color amberBg = Color(0xFFFEF3C7);
  static const Color amberBorder = Color(0xFFFDE68A);

  static const Color roseIcon = Color(0xFFDC2626);
  static const Color roseBg = Color(0xFFFEE2E2);
  static const Color roseBorder = Color(0xFFFECDD3);

  // Room-status colors (mapped to vibrant + pastel pairs)
  static const Color statusFree = emeraldIcon;
  static const Color statusFreeBg = emeraldBg;

  static const Color statusOccupied = Color(0xFFEA580C);
  static const Color statusOccupiedBg = amberBg;

  static const Color statusMaintenance = textSecondary;
  static const Color statusMaintenanceBg = surfaceMuted;

  static const Color statusBlocked = Color(0xFFE11D48);
  static const Color statusBlockedBg = roseBg;

  static ThemeData lightTheme() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: primaryNavy,
      brightness: Brightness.light,
      surface: surfaceWhite,
    );

    const baseTextTheme = TextTheme(
      headlineSmall: TextStyle(
        fontFamily: 'Google Sans',
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Google Sans',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Google Sans',
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      ),
      titleSmall: TextStyle(
        fontFamily: 'Google Sans',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Google Sans',
        fontSize: 14,
        color: textSecondary,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Google Sans',
        fontSize: 12,
        color: textMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Google Sans',
      colorScheme: baseScheme.copyWith(
        primary: primaryNavy,
        secondary: primaryTeal,
        surface: surfaceWhite,
      ),
      scaffoldBackgroundColor: canvasBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceWhite,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Google Sans',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        shape: Border(
          bottom: BorderSide(color: borderLight, width: 1),
        ),
      ),
      cardTheme: CardTheme(
        color: surfaceWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderLight, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: borderLight,
        thickness: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceWhite,
        hintStyle: const TextStyle(color: textHint, fontSize: 13),
        labelStyle: const TextStyle(color: textMuted, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: searchActiveBorder, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryNavy,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: borderLight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceMuted,
        selectedColor: blueBg,
        side: const BorderSide(color: borderLight),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        labelStyle: const TextStyle(
          color: textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: blueIcon,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: const WidgetStatePropertyAll(
            BorderSide(color: borderLight),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return primaryIndigo;
            return surfaceWhite;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return Colors.white;
            return textSecondary;
          }),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: surfaceWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: borderLight),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      textTheme: baseTextTheme,
    );
  }
}
