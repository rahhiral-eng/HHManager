import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import 'account_settings_screen.dart';
import 'agreements_screen.dart';
import 'analytics_screen.dart';
import 'app_settings_screen.dart';
import 'closing_screen.dart';
import 'drive_backup_screen.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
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
                  leading: const Icon(Icons.manage_accounts_outlined),
                  title: const Text('Account Settings'),
                  subtitle: Text(
                    'Owner Details And Manage Properties.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const AccountSettingsScreen()));
                    setState(() {});
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.folder_shared_outlined),
                  title: const Text('Tenant Vault'),
                  subtitle: Text(
                    'Tenant Records, Deposits, IDs, Documents, Expiry.',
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
                  leading: const Icon(Icons.cloud_sync_outlined),
                  title: Text(
                      kIsWeb ? 'Backup & Restore' : 'Google Account & Backup'),
                  subtitle: Text(
                    kIsWeb
                        ? 'Save A Backup File Or Restore One.'
                        : 'Switch Account And Set Backup Frequency.',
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
                  leading: const Icon(Icons.tune),
                  title: const Text('App Settings'),
                  subtitle: Text(
                    'Theme And Font Size.',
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
                  leading: const Icon(Icons.lock_clock_outlined),
                  title: const Text('Closing & Lock'),
                  subtitle: Text(
                    'Close & Lock A Month Or Financial Year.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const ClosingScreen()));
                    setState(() {});
                  },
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
