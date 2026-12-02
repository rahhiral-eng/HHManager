import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'screens/splash_screen.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';
import 'web_support/web_support.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) initWebDatabase();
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
    // When following the system theme, notify AppSettings so every screen
    // (including AppColors-based widgets, not just ThemeData consumers)
    // rebuilds with the new brightness - no manual tab switch needed.
    if (AppSettings.instance.themeMode == 'system') {
      AppSettings.instance.refreshBrightness();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final mode = AppSettings.instance.themeMode;
        final scale = AppSettings.instance.fontScale;
        // Single source of truth for OS brightness (context-free), used for
        // BOTH the MaterialApp theme and AppColors so they can never disagree
        // or invert relative to each other.
        final deviceDark =
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark;
        final effectiveDark =
            mode == 'dark' || (mode == 'system' && deviceDark);
        // AppColors' 'system' branch reads systemDark; keep it aligned.
        AppSettings.instance.systemDark = deviceDark;
        return MaterialApp(
          title: "Rentavya",
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          // Explicit light/dark (not ThemeMode.system) so the theme matches
          // the exact same brightness AppColors uses.
          themeMode: effectiveDark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) {
            final mq = MediaQuery.of(context);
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
