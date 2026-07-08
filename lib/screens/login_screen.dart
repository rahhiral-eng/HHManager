import 'package:flutter/material.dart';

import '../database/db_helper.dart';
import '../services/drive_backup_service.dart';
import '../services/settings_service.dart';
import 'home_shell.dart';

/// Mandatory first-run sign-in. The user cannot proceed into the app without
/// signing in with Google (so their data always has a backup home). After the
/// first sign-in, the splash restores the session silently and this screen is
/// not shown again unless the Google session breaks.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;
  String? _error;
  String _status = '';

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
      _status = '';
    });
    bool ok = false;
    try {
      ok = await DriveBackupService.instance.signIn();
    } catch (e) {
      _error = 'Sign-in error: $e';
    }
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _busy = false;
        _error ??=
            'Sign-in was not completed. Please try again with a Google account.';
      });
      return;
    }

    // #5 - fill the owner name from the Google account if not set yet.
    final drive = DriveBackupService.instance;
    final s = AppSettings.instance;
    if (s.owner.trim().isEmpty && (drive.signedInName ?? '').isNotEmpty) {
      await s.saveOwnerDetails(
        brandName: s.brandName,
        owner: drive.signedInName!,
        phone: s.phone,
        panNumber: s.panNumber,
      );
    }

    // #9 - if this device has no data yet but a Drive backup exists, restore
    // it automatically, then reload.
    try {
      final noData = await s.hasNoProperty();
      if (noData) {
        setState(() => _status = 'Checking Google Drive for a backup...');
        final backups = await drive.listRemoteBackups();
        if (backups.isNotEmpty) {
          setState(() => _status = 'Restoring your data from Google Drive...');
          final restored = await drive.restoreFromDrive(backups.first.id);
          if (restored) {
            await AppSettings.instance.load(); // reload from restored DB
            if (!mounted) return;
            await _showRestoredDialog();
          }
        }
      }
    } catch (_) {
      // If auto-restore fails, continue into the app; the user can restore
      // manually from Google Account & Backup.
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeShell()),
    );
  }

  Future<void> _showRestoredDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Data Restored'),
        content: const Text(
            'Your previous data has been restored from Google Drive. '
            'The app will now reload with your data.'),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Image.asset('assets/logo.png', width: 220),
              const SizedBox(height: 24),
              const Text(
                'Sign in to continue',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0D1B2A)),
              ),
              const SizedBox(height: 8),
              const Text(
                'Rentavya uses your Google account to keep an automatic '
                'backup of your data on your own Google Drive. Your data is '
                'private to your account.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF5A6B7B)),
              ),
              const SizedBox(height: 28),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0x14D9534F),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0x55D9534F)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                        color: Color(0xFFB23B37), fontSize: 12),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              _busy
                  ? Column(
                      children: [
                        const Center(
                            child: CircularProgressIndicator(
                                color: Color(0xFF1565C0))),
                        if (_status.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(_status,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFF5A6B7B))),
                        ],
                      ],
                    )
                  : ElevatedButton.icon(
                      onPressed: _signIn,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.login),
                      label: const Text('Sign In With Google',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
              const SizedBox(height: 12),
              const Text(
                'A Google sign-in is required to use Rentavya.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Color(0xFF8A99A8)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
