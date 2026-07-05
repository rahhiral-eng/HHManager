import 'package:flutter/material.dart';

import 'screens/splash_screen.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HoodasHomesApp());
}

class HoodasHomesApp extends StatelessWidget {
  const HoodasHomesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final isLight = AppSettings.instance.themeMode == 'light';
        final scale = AppSettings.instance.fontScale;
        return MaterialApp(
          title: "Hooda's Homes Manager",
          debugShowCheckedModeBanner: false,
          theme: isLight ? AppTheme.light : AppTheme.dark,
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
