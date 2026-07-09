import 'package:flutter/material.dart';

import 'screens/splash_screen.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RentavyaApp());
}

class RentavyaApp extends StatefulWidget {
  const RentavyaApp({super.key});

  @override
  State<RentavyaApp> createState() => _RentavyaAppState();
}

class _RentavyaAppState extends State<RentavyaApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    // When following the system theme, rebuild so every widget re-resolves
    // its colours for the new brightness (fixes leftover colours in System
    // mode when the OS light/dark setting changes).
    if (AppSettings.instance.themeMode == 'system' && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final mode = AppSettings.instance.themeMode;
        final scale = AppSettings.instance.fontScale;
        final themeMode = mode == 'light'
            ? ThemeMode.light
            : mode == 'dark'
                ? ThemeMode.dark
                : ThemeMode.system;
        return MaterialApp(
          title: "Rentavya",
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            // Keep AppColors in sync with the theme MaterialApp actually used,
            // so 'System' mode resolves colours from one source of truth.
            AppSettings.instance.systemDark =
                mq.platformBrightness == Brightness.dark;
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            );
          },
          home: const SplashScreen(),
        );
      },
    );
  }
}
