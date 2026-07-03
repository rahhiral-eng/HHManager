import 'package:flutter/material.dart';

import '../services/settings_service.dart';

class Gold {
  static const Color gold = Color(0xFFD4AF37);
  static const Color goldLight = Color(0xFFE8C96A);
}

/// Dynamic palette: getters resolve to the active theme's colours.
/// gold/goldLight/success/warning/danger stay const (same in both themes).
class AppColors {
  static bool get _light => AppSettings.instance.themeMode == 'light';

  static const Color gold = Gold.gold;
  static const Color goldLight = Gold.goldLight;
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFCF9126);
  static const Color danger = Color(0xFFD9534F);

  static Color get background =>
      _light ? const Color(0xFFF7F4EC) : const Color(0xFF0B0B0B);
  static Color get card =>
      _light ? const Color(0xFFFFFFFF) : const Color(0xFF1B1B1B);
  static Color get cardBorder =>
      _light ? const Color(0xFFE3DAC0) : const Color(0xFF2E2A1F);
  static Color get textPrimary =>
      _light ? const Color(0xFF1A1A1A) : const Color(0xFFFFFFFF);
  static Color get textSecondary =>
      _light ? const Color(0xFF6B6B6B) : const Color(0xFFB8B8B8);
}

class AppTheme {
  static ThemeData get dark => _build(Brightness.dark);
  static ThemeData get light => _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final bool isLight = brightness == Brightness.light;
    final Color bg =
        isLight ? const Color(0xFFF7F4EC) : const Color(0xFF0B0B0B);
    final Color card =
        isLight ? const Color(0xFFFFFFFF) : const Color(0xFF1B1B1B);
    final Color border =
        isLight ? const Color(0xFFE3DAC0) : const Color(0xFF2E2A1F);
    final Color textPrimary =
        isLight ? const Color(0xFF1A1A1A) : Colors.white;
    final Color textSecondary =
        isLight ? const Color(0xFF6B6B6B) : const Color(0xFFB8B8B8);

    final scheme = ColorScheme.fromSeed(
      seedColor: Gold.gold,
      brightness: brightness,
    ).copyWith(
      primary: Gold.gold,
      onPrimary: Colors.black,
      secondary: Gold.goldLight,
      surface: card,
      onSurface: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: Gold.gold,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          color: Gold.gold,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Gold.gold,
          foregroundColor: Colors.black,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Gold.gold,
          side: const BorderSide(color: Gold.gold),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Gold.gold),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Gold.gold,
        foregroundColor: Colors.black,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        labelStyle: TextStyle(color: textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Gold.gold, width: 1.4),
        ),
      ),
      dividerColor: border,
      listTileTheme: ListTileThemeData(
        iconColor: Gold.gold,
        textColor: textPrimary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: card,
        contentTextStyle: TextStyle(color: textPrimary),
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: card,
        selectedItemColor: Gold.gold,
        unselectedItemColor: textSecondary,
      ),
    );
  }
}
