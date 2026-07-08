import 'package:flutter/material.dart';

import 'screens/splash_screen.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RentavyaApp());
}

class RentavyaApp extends StatelessWidget {
  const RentavyaApp({super.key});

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
