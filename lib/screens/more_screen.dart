import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../services/backup_service.dart';
import '../theme/app_theme.dart';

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
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text(
            'This replaces ALL current data in the app with the data from '
            'the backup file you select. This cannot be undone.\n\n'
            'Tip: export a backup of the current data first.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Choose file')),
        ],
      ),
    );
    if (sure != true) return;

    setState(() => _busy = true);
    final ok = await BackupService.restoreBackup();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? 'Backup restored. Pull down to refresh, or reopen the app.'
            : 'Restore cancelled.')));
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
                  Property.name,
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 18,
                      fontWeight: FontWeight.w800),
                ),
                const Text(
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
                  leading:
                      const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Export backup'),
                  subtitle: const Text(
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
                  subtitle: const Text(
                    'Load data from a previously exported backup file.',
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
                  Text('Owner: ${Property.owner}',
                      style: const TextStyle(color: AppColors.textSecondary)),
                  Text('Phone: ${Property.phone}',
                      style: const TextStyle(color: AppColors.textSecondary)),
                  Text('Address: ${Property.address}',
                      style: const TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
