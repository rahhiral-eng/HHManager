import 'dart:io';

import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/settings_service.dart';
import 'drive_backup_screen.dart';
import '../theme/app_theme.dart';
import 'settings_screen.dart';
import 'app_settings_screen.dart';
import 'agreements_screen.dart';
import 'analytics_screen.dart';
import 'properties_screen.dart';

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
        title: const Text('Restore Backup'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'browse'),
            child: const ListTile(
              leading: Icon(Icons.folder_open_outlined),
              title: Text('Browse For A Backup File'),
              subtitle: Text(
                'Pick a backup from anywhere - Downloads, Google Drive, '
                'SD card, etc. Use this after reinstalling.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'local'),
            child: const ListTile(
              leading: Icon(Icons.history),
              title: Text('Backups Saved In This App'),
              subtitle: Text(
                'Only available if you exported on this install.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
    if (choice == 'browse') {
      await _confirmRestore(browse: true);
    } else if (choice == 'local') {
      await _restoreFromLocalList();
    }
  }

  Future<void> _confirmRestore({required bool browse, String? path}) async {
    if (browse) {
      // Pick the file first, then confirm (so cancel in the picker is silent).
      setState(() => _busy = true);
      final ok = await BackupService.browseAndRestore();
      if (!mounted) return;
      setState(() => _busy = false);
      if (!ok) return; // cancelled or failed silently
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Backup restored. Please close and reopen the app to see it.')));
      return;
    }

    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore This Backup?'),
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
    final ok = await BackupService.restoreFrom(path!);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? 'Backup restored. Please close and reopen the app to see it.'
            : 'Restore failed.')));
  }

  Future<void> _restoreFromLocalList() async {
    final backups = await BackupService.listBackups();
    if (!mounted) return;
    if (backups.isEmpty) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('No In-App Backups'),
          content: const Text(
              'There are no backups saved on this install. Use "Browse for a '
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
        title: const Text('Choose A Backup'),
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
    await _confirmRestore(browse: false, path: chosen);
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
                Image.asset('assets/logo.png', width: 150),
                const SizedBox(height: 6),
                const Text(
                  'Rentavya',
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 20,
                      fontWeight: FontWeight.w800),
                ),
                Text(
                  'Version 1.0',
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _ownerDetailsCard(),
          const SizedBox(height: 14),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.insights_outlined),
                  title: const Text('Analytics'),
                  subtitle: Text(
                    'Ranking, Comparison, And Smart Insights.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const AnalyticsScreen()));
                    setState(() {});
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.folder_shared_outlined),
                  title: const Text('Tenant\'s Documents'),
                  subtitle: Text(
                    'Agreements, Deposits, IDs, Verification, Expiry.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const AgreementsScreen()));
                    setState(() {});
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.apartment_outlined),
                  title: const Text('Manage Properties'),
                  subtitle: Text(
                    'Add Or Switch Between Buildings / Properties.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const PropertiesScreen()));
                    setState(() {});
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.tune),
                  title: const Text('App Settings'),
                  subtitle: Text(
                    'Theme (Dark / Light) And Font Size.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const AppSettingsScreen()));
                    setState(() {});
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: const Text('Business Settings'),
                  subtitle: Text(
                    'Name, Address, Logo, Payment QR, Owner, PAN.',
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
                  leading: const Icon(Icons.cloud_sync_outlined),
                  title: const Text('Google Drive Backup'),
                  subtitle: Text(
                    'Sign In And Back Up To Your Own Google Drive.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const DriveBackupScreen()));
                    setState(() {});
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Export Backup'),
                  subtitle: Text(
                    'Save All Data As A File - Send It To Drive Or WhatsApp.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: _busy ? null : _export,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.settings_backup_restore),
                  title: const Text('Restore Backup'),
                  subtitle: Text(
                    'Restore Data From A Backup File.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: _busy ? null : _restore,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ownerDetailsCard() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: FutureBuilder<List<Property>>(
          future: DBHelper.instance.getProperties(),
          builder: (context, snap) {
            final props = snap.data ?? const <Property>[];
            final s = AppSettings.instance;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Owner Details',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 8),
                if (s.brandName.isNotEmpty) _kv('Brand', s.brandName),
                _kv('Owner Name', s.owner.isEmpty ? 'Not set' : s.owner),
                _kv('Phone Number', s.phone.isEmpty ? 'Not set' : s.phone),
                _kv('PAN Number',
                    s.panNumber.isEmpty ? 'Not set' : s.panNumber),
                _kv('Properties', '${props.length}'),
                if (props.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 2),
                    child: Text(
                      props.map((p) => p.name).join(', '),
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Text(k,
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
            Expanded(
              child: Text(v,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}
