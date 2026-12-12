import 'package:flutter/material.dart';

/// Shared theme and room-status colors used across Rough UI screens.
class AppTheme {
  static const Color primaryNavy = Color(0xFF1E3A5F);

  static const Color statusFree = Color(0xFF2E7D32);
  static const Color statusFreeBg = Color(0xFFE8F5E9);

  static const Color statusOccupied = Color(0xFFEF6C00);
  static const Color statusOccupiedBg = Color(0xFFFFF3E0);

  static const Color statusMaintenance = Color(0xFF616161);
  static const Color statusMaintenanceBg = Color(0xFFEEEEEE);

  static const Color statusBlocked = Color(0xFF1A237E);
  static const Color statusBlockedBg = Color(0xFFE8EAF6);

  static ThemeData lightTheme() {
    return ThemeData(
      useMaterial3: true,
      colorSchemeSeed: primaryNavy,
      scaffoldBackgroundColor: const Color(0xFFF6F8FB),
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryNavy,
        foregroundColor: Colors.white,
        centerTitle: false,
      ),
    );
  }
}
