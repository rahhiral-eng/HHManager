import 'package:flutter/material.dart';

import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HoodasHomesApp());
}

class HoodasHomesApp extends StatelessWidget {
  const HoodasHomesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Hooda's Homes Manager",
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const SplashScreen(),
    );
  }
}
