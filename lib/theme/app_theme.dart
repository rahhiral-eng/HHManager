import 'package:flutter/material.dart';

import '../services/settings_service.dart';

/// Brand accent (blue, matching the Rentavya logo). The property name `gold`
/// is kept as an alias so existing references stay valid - its value is now
/// blue.
class Brand {
  static const Color primary = Color(0xFF1E88E5); // works on light + dark
  static const Color primaryLight = Color(0xFF64B5F6);
}

/// Dynamic palette: getters resolve to the active theme's colours.
/// The accent + status colours stay const (same in both themes).
class AppColors {
  /// Resolves whether the UI should render light. Supports 'light', 'dark',
  /// and 'system' (which follows the OS brightness).
  static bool get _light {
    final m = AppSettings.instance.themeMode;
    if (m == 'dark') return false;
    if (m == 'light') return true;
    // system: use the OS brightness resolved by the root widget from
    // MediaQuery - the same source MaterialApp uses - so they never disagree.
    return !AppSettings.instance.systemDark;
  }

  /// Public effective-brightness check for widgets that style themselves
  /// (e.g. custom gradients) instead of relying on ThemeData.
  static bool get isLight => _light;

  static const Color gold = Brand.primary; // accent (blue)
  static const Color goldLight = Brand.primaryLight;
  static const Color success = Color(0xFF2E9E5B);
  static const Color warning = Color(0xFFE0871B);
  static const Color danger = Color(0xFFD9534F);

  static Color get background =>
      _light ? const Color(0xFFF4F8FD) : const Color(0xFF0D1B2A);
  static Color get card =>
      _light ? const Color(0xFFFFFFFF) : const Color(0xFF152A3E);
  static Color get cardBorder =>
      _light ? const Color(0xFFD6E4F0) : const Color(0xFF24405C);
  static Color get textPrimary =>
      _light ? const Color(0xFF0D1B2A) : const Color(0xFFFFFFFF);
  static Color get textSecondary =>
      _light ? const Color(0xFF5A6B7B) : const Color(0xFFAFC2D4);
}

class AppTheme {
  static ThemeData get dark => _build(Brightness.dark);
  static ThemeData get light => _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final bool isLight = brightness == Brightness.light;
    final Color bg =
        isLight ? const Color(0xFFF4F8FD) : const Color(0xFF0D1B2A);
    final Color card =
        isLight ? const Color(0xFFFFFFFF) : const Color(0xFF152A3E);
    final Color border =
        isLight ? const Color(0xFFD6E4F0) : const Color(0xFF24405C);
    final Color textPrimary =
        isLight ? const Color(0xFF0D1B2A) : Colors.white;
    final Color textSecondary =
        isLight ? const Color(0xFF5A6B7B) : const Color(0xFFAFC2D4);

    final scheme = ColorScheme.fromSeed(
      seedColor: Brand.primary,
      brightness: brightness,
    ).copyWith(
      primary: Brand.primary,
      onPrimary: Colors.white,
      secondary: Brand.primaryLight,
      surface: card,
      onSurface: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: Brand.primary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          color: Brand.primary,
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
          backgroundColor: Brand.primary,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Brand.primary,
          side: const BorderSide(color: Brand.primary),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Brand.primary),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Brand.primary,
        foregroundColor: Colors.white,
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
          borderSide: const BorderSide(color: Brand.primary, width: 1.4),
        ),
      ),
      dividerColor: border,
      listTileTheme: ListTileThemeData(
        iconColor: Brand.primary,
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
        selectedItemColor: Brand.primary,
        unselectedItemColor: textSecondary,
      ),
    );
  }
}
