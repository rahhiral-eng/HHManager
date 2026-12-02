import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../services/drive_backup_service.dart';
import '../services/settings_service.dart';
import 'bills_screen.dart';
import 'dashboard_screen.dart';
import 'expenses_screen.dart';
import 'more_screen.dart';
import 'reports_screen.dart';
import 'rooms_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Silent auto-backup: if a backup is due and the user is (or can be)
    // signed in, back up quietly in the background on app open.
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAutoBackup());
  }

  Future<void> _maybeAutoBackup() async {
    final s = AppSettings.instance;
    if (!s.isBackupDue) return;
    if (kIsWeb) {
      // iPhone web app: data lives only on the phone, so nudge the user to
      // save a backup file (Safari cannot back up silently).
      if (await s.hasNoProperty()) return;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 6),
          content: Text(
              'Backup due: Settings > Backup & Restore > Save Backup File.'),
        ),
      );
      return;
    }
    final drive = DriveBackupService.instance;
    // Only proceed if a silent (non-interactive) sign-in succeeds - we never
    // pop a sign-in dialog automatically.
    final ok = await drive.trySilentSignIn();
    if (!ok) return;
    try {
      final done = await drive.backup();
      if (done) {
        await s.markBackedUpNow();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Backed up to Google Drive.')),
          );
        }
      }
    } catch (_) {
      // Silent - never interrupt the user for an auto-backup failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final pages = [
          DashboardScreen(key: UniqueKey()),
          RoomsScreen(key: UniqueKey()),
          BillsScreen(key: UniqueKey()),
          ExpensesScreen(key: UniqueKey()),
          ReportsScreen(key: UniqueKey()),
          MoreScreen(key: UniqueKey()),
        ];

        return Scaffold(
          body: pages[_index],
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _index,
            onTap: (i) => setState(() => _index = i),
            type: BottomNavigationBarType.fixed,
            selectedFontSize: 11,
            unselectedFontSize: 10,
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.meeting_room_outlined), label: 'Rooms'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.receipt_long_outlined), label: 'Bills'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.account_balance_wallet_outlined),
                  label: 'Expenses'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.bar_chart_outlined), label: 'Reports'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.settings_outlined), label: 'Settings'),
            ],
          ),
        );
      },
    );
  }
}
