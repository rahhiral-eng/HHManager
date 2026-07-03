import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../services/backup_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import 'settings_screen.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    final ok = await BackupService.exportBackup();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nothing to back up yet.')));
    }
  }

  Future<void> _restore() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Restore backup'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'browse'),
            child: const ListTile(
              leading: Icon(Icons.folder_open_outlined),
              title: Text('Browse for a backup file'),
              subtitle: Text(
                'Pick a .db file from your phone, Google Drive, Downloads, etc.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'local'),
            child: const ListTile(
              leading: Icon(Icons.history),
              title: Text('Restore a backup made in this app'),
            ),
          ),
        ],
      ),
    );
    if (choice == null) return;
    if (choice == 'browse') {
      await _confirmAndRestore(browse: true);
    } else {
      await _restoreFromLocal();
    }
  }

  Future<void> _confirmAndRestore({required bool browse, String? path}) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore this backup?'),
        content: const Text(
            'This replaces ALL current data with the data from the selected '
            'backup. This cannot be undone.'),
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
    final ok = browse
        ? await BackupService.browseAndRestore()
        : await BackupService.restoreFrom(path!);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? 'Backup restored. Please close and reopen the app to see it.'
            : 'Restore cancelled or failed.')));
  }

  Future<void> _restoreFromLocal() async {
    final backups = await BackupService.listBackups();
    if (!mounted) return;
    if (backups.isEmpty) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('No in-app backups'),
          content: const Text(
              'There are no backups made in this app yet. Use "Browse for a '
              'backup file" to restore one you saved elsewhere.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK')),
          ],
        ),
      );
      return;
    }
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose a backup'),
        children: [
          for (final b in backups)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, b.path),
              child: ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(b.label, style: const TextStyle(fontSize: 13)),
              ),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    await _confirmAndRestore(browse: false, path: chosen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Center(
            child: Column(
              children: [
                Image.asset('assets/logo.png', width: 130),
                const SizedBox(height: 6),
                const Text(
                  AppSettings.instance.businessName,
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 18,
                      fontWeight: FontWeight.w800),
                ),
                Text(
                  'Version 1.2',
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: const Text('Business settings'),
                  subtitle: Text(
                    'Name, address, logo, payment QR, theme.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const SettingsScreen()));
                    setState(() {});
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Export backup'),
                  subtitle: Text(
                    'Save all data as a file - you can send it to Google Drive or WhatsApp.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: _busy ? null : _export,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.settings_backup_restore),
                  title: const Text('Restore backup'),
                  subtitle: Text(
                    'Restore data from a backup saved on this phone.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: _busy ? null : _restore,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Property',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 8),
                  Text('Owner: ${AppSettings.instance.owner}',
                      style: TextStyle(color: AppColors.textSecondary)),
                  Text('Phone: ${AppSettings.instance.phone}',
                      style: TextStyle(color: AppColors.textSecondary)),
                  Text('Address: ${AppSettings.instance.address}',
                      style: TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
