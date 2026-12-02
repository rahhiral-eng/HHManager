import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../services/backup_service.dart';
import '../services/drive_backup_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import '../web_support/web_support.dart';
import 'login_screen.dart';

/// Google Drive backup: sign in with the user's OWN account, back up / restore
/// to that account's Drive, and choose an automatic backup frequency.
class DriveBackupScreen extends StatefulWidget {
  const DriveBackupScreen({super.key});

  @override
  State<DriveBackupScreen> createState() => _DriveBackupScreenState();
}

class _DriveBackupScreenState extends State<DriveBackupScreen> {
  final _drive = DriveBackupService.instance;
  bool _busy = false;
  String? _email;

  @override
  void initState() {
    super.initState();
    _refreshAccount();
  }

  Future<void> _refreshAccount() async {
    await _drive.trySilentSignIn();
    if (!mounted) return;
    setState(() => _email = _drive.signedInEmail);
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    final ok = await _drive.signIn();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _email = _drive.signedInEmail;
    });
    _snack(ok ? 'Signed in as ${_drive.signedInEmail}' : 'Sign-in cancelled.');
  }

  Future<void> _signOut() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign Out?'),
        content: const Text(
            'Rentavya requires a Google sign-in. Signing out will return you '
            'to the login screen.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sign Out')),
        ],
      ),
    );
    if (sure != true) return;
    await _drive.signOut();
    if (!mounted) return;
    // Return to the mandatory login screen (can't use the app without login).
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _switchAccount() async {
    setState(() => _busy = true);
    final ok = await _drive.switchAccount();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _email = _drive.signedInEmail;
    });
    _snack(ok
        ? 'Now signed in as ${_drive.signedInEmail}'
        : 'Account switch cancelled.');
  }

  Future<void> _backupNow() async {
    setState(() => _busy = true);
    try {
      final ok = await _drive.backup();
      if (ok) {
        await AppSettings.instance.markBackedUpNow();
        _snack('Backed up to Google Drive.');
      } else {
        _snack('Backup failed. Make sure you are signed in and online.');
      }
    } catch (e) {
      _snack('Backup error: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    final backups = await _drive.listRemoteBackups();
    if (!mounted) return;
    setState(() => _busy = false);
    if (backups.isEmpty) {
      _snack('No backups found on your Google Drive.');
      return;
    }
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Restore Which Backup?'),
        children: [
          for (final b in backups)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, b.id),
              child: ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: Text(b.label),
              ),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore From Drive?'),
        content: const Text(
            'This will replace all current data on this device with the '
            'selected backup. Continue?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restore')),
        ],
      ),
    );
    if (sure != true) return;
    setState(() => _busy = true);
    try {
      final ok = await _drive.restoreFromDrive(chosen);
      _snack(ok
          ? 'Restore complete. Please restart the app to see your data.'
          : 'Restore failed.');
    } catch (e) {
      _snack('Restore error: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _restoreFromFile() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore From A File?'),
        content: const Text(
            'Pick a backup file (e.g. one exported from an older version). '
            'This replaces all current data on this device.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Choose File')),
        ],
      ),
    );
    if (sure != true) return;
    setState(() => _busy = true);
    final ok = await BackupService.browseAndRestore();
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(ok
        ? 'Restored from file. Please restart the app to see your data.'
        : 'Restore cancelled or failed.');
  }

  @override
  Widget build(BuildContext context) {
    final s = AppSettings.instance;
    if (kIsWeb) return _buildWeb(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Google Account & Backup')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ---- Account card ----
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.account_circle_outlined,
                            color: AppColors.gold, size: 30),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _email == null
                                ? 'Not signed in'
                                : 'Signed in as\n$_email',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Backups are saved to the Google Drive of whichever '
                      'account is signed in here. Each person should sign in '
                      'with their own account.',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    if (_email == null)
                      ElevatedButton.icon(
                        onPressed: _signIn,
                        icon: const Icon(Icons.login),
                        label: const Text('Sign In With Google'),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _switchAccount,
                              icon: const Icon(Icons.switch_account),
                              label: const Text('Switch'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _signOut,
                              icon: const Icon(Icons.logout),
                              label: const Text('Sign Out'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // ---- Backup / Restore actions ----
            if (_email != null) ...[
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.backup_outlined),
                      title: const Text('Back Up Now'),
                      subtitle: Text(
                        s.lastDriveBackup.isEmpty
                            ? 'Never backed up yet'
                            : 'Last: ${_friendly(s.lastDriveBackup)}',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12),
                      ),
                      onTap: _backupNow,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.restore_outlined),
                      title: const Text('Restore From Drive'),
                      subtitle: Text(
                        'Choose the latest or previous backup.',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12),
                      ),
                      onTap: _restore,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.file_open_outlined),
                      title: const Text('Restore From A File'),
                      subtitle: Text(
                        'Import a backup file (e.g. migrating from an older version).',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12),
                      ),
                      onTap: _restoreFromFile,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],

            // ---- Frequency ----
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Automatic Backup',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(
                      'When due, backups run quietly on app open (you must be '
                      'signed in). Choose how often.',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    for (final opt in const [
                      ('manual', 'Manual only'),
                      ('daily', 'Daily'),
                      ('weekly', 'Weekly (recommended)'),
                      ('monthly', 'Monthly'),
                    ])
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: opt.$1,
                        groupValue: s.backupFrequency,
                        activeColor: AppColors.gold,
                        title: Text(opt.$2),
                        onChanged: (v) async {
                          if (v == null) return;
                          await s.setBackupFrequency(v);
                          setState(() {});
                        },
                      ),
                  ],
                ),
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 20),
                child: Center(
                    child:
                        CircularProgressIndicator(color: AppColors.gold)),
              ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // iPhone web app: no Google sign-in. Data lives in Safari's storage on this
  // phone, so backups are files the user saves (Files, iCloud Drive, Google
  // Drive app, WhatsApp...). The same .db file restores on Android too.
  // ---------------------------------------------------------------------

  Future<void> _webSaveBackup() async {
    setState(() => _busy = true);
    try {
      final ok = await BackupService.exportBackup();
      if (ok) await AppSettings.instance.markBackedUpNow();
      _snack(ok ? 'Backup file ready. Save it to Files or iCloud Drive.'
          : 'Nothing to back up yet.');
    } catch (e) {
      _snack('Backup error: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _webRestore() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore From A File?'),
        content: const Text(
            'Pick a Rentavya backup file (.db) - from this iPhone or one '
            'exported from the Android app. This replaces all current data '
            'on this iPhone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Choose File')),
        ],
      ),
    );
    if (sure != true) return;
    setState(() => _busy = true);
    bool ok = false;
    try {
      ok = await BackupService.browseAndRestore();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      _snack('Restore cancelled, or that is not a Rentavya backup file.');
      return;
    }
    _snack('Restored. Reloading...');
    await Future.delayed(const Duration(milliseconds: 800));
    reloadWebApp();
  }

  Widget _buildWeb(BuildContext context) {
    final s = AppSettings.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.phone_iphone,
                        color: AppColors.gold, size: 30),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Your data is stored on this iPhone only. Save a '
                        'backup file regularly (to Files, iCloud Drive or '
                        'the Google Drive app) so you never lose it. Backup '
                        'files work on both iPhone and Android.',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: const Text('Save Backup File'),
                    subtitle: Text(
                      s.lastDriveBackup.isEmpty
                          ? 'Never backed up yet'
                          : 'Last: ${_friendly(s.lastDriveBackup)}',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    onTap: _webSaveBackup,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.file_open_outlined),
                    title: const Text('Restore From A File'),
                    subtitle: Text(
                      'Also use this to move your data from the Android app.',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    onTap: _webRestore,
                  ),
                ],
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 20),
                child: Center(
                    child:
                        CircularProgressIndicator(color: AppColors.gold)),
              ),
          ],
        ),
      ),
    );
  }

  String _friendly(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    final days = DateTime.now().difference(d).inDays;
    if (days == 0) return 'today';
    if (days == 1) return 'yesterday';
    return '$days days ago';
  }
}
