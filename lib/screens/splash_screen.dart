import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../services/drive_backup_service.dart';
import '../services/settings_service.dart';
import 'home_shell.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..forward();
    _boot();
  }

  Future<void> _boot() async {
    bool signedIn = false;
    try {
      // Load business settings (branding, theme) before entering the app.
      await AppSettings.instance.load();
    } catch (_) {
      // Never let a load error trap the user on the splash forever.
    }
    if (kIsWeb) {
      // iPhone web app: no Google sign-in; data is backed up to a file.
      signedIn = true;
    } else {
      try {
        // Try to restore a previous Google session silently.
        signedIn = await DriveBackupService.instance.trySilentSignIn();
      } catch (_) {
        signedIn = false;
      }
    }
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
          builder: (_) => signedIn ? const HomeShell() : const LoginScreen()),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _controller, curve: Curves.easeIn),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/logo.png', width: 300),
              const SizedBox(height: 28),
              SizedBox(
                width: 120,
                child: LinearProgressIndicator(
                  color: Color(0xFF1565C0),
                  backgroundColor: Color(0x221565C0),
                  minHeight: 2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
