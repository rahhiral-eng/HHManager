import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../services/drive_backup_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// Features 2 & 11 - Monthly Closing & Lock, and Annual Financial Closing.
/// Closing a month verifies all occupied rooms are billed and bills are paid,
/// backs up, and locks the month against edits. Annual closing summarises the
/// financial year and can lock the whole year.
class ClosingScreen extends StatefulWidget {
  const ClosingScreen({super.key});

  @override
  State<ClosingScreen> createState() => _ClosingScreenState();
}

class _ClosingScreenState extends State<ClosingScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int _year = DateTime.now().year;
  bool _busy = false;

  String get _monthKey => Fmt.monthKey(_month);
  int get _pid => AppSettings.instance.activePropertyId;

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(m)));
  }

  // ---------------------------------------------------------- Monthly close

  Future<void> _monthClose() async {
    setState(() => _busy = true);
    final readiness = await DBHelper.instance
        .monthCloseReadiness(propertyId: _pid, monthKey: _monthKey);
    final alreadyLocked = await DBHelper.instance.isPeriodLocked(
        propertyId: _pid, scope: 'month', periodKey: _monthKey);
    if (!mounted) return;
    setState(() => _busy = false);

    if (alreadyLocked) {
      _showUnlockDialog('month', _monthKey,
          '${Fmt.monthLabel(_monthKey)} is already closed and locked.');
      return;
    }

    final missing = (readiness['missingBills'] as List).cast<String>();
    final unpaid = (readiness['unpaidBills'] as List).cast<String>();
    final ready = readiness['ready'] as bool;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Close ${Fmt.monthLabel(_monthKey)}?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Occupied rooms: ${readiness['occupiedCount']} | '
                'Bills generated: ${readiness['billedCount']}',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
              if (missing.isNotEmpty) ...[
                const Text('Occupied rooms with NO bill this month:',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.danger)),
                for (final m in missing)
                  Text('  • $m', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
              ],
              if (unpaid.isNotEmpty) ...[
                const Text('Bills not fully paid:',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.warning)),
                for (final u in unpaid)
                  Text('  • $u', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
              ],
              if (ready)
                const Text(
                  'Everything looks complete. Closing will back up your data '
                  'and lock this month so it can\'t be edited by accident.',
                  style: TextStyle(fontSize: 13, color: AppColors.success),
                )
              else
                const Text(
                  'You can still close, but the items above are incomplete. '
                  'Closing will back up and lock this month regardless.',
                  style: TextStyle(fontSize: 13),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _performMonthClose();
            },
            child: const Text('Back Up & Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _performMonthClose() async {
    setState(() => _busy = true);
    // Best-effort backup before locking.
    String backupNote = 'Backup skipped (not signed in).';
    try {
      if (DriveBackupService.instance.isSignedIn ||
          await DriveBackupService.instance.trySilentSignIn()) {
        final ok = await DriveBackupService.instance.backup();
        if (ok) {
          await AppSettings.instance.markBackedUpNow();
          backupNote = 'Backed up to Google Drive.';
        } else {
          backupNote = 'Backup failed - month still locked.';
        }
      }
    } catch (_) {
      backupNote = 'Backup error - month still locked.';
    }
    await DBHelper.instance
        .lockPeriod(propertyId: _pid, scope: 'month', periodKey: _monthKey);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack('${Fmt.monthLabel(_monthKey)} closed & locked. $backupNote');
  }

  void _showUnlockDialog(String scope, String key, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Already Locked'),
        content: Text('$message\n\nUnlock it to allow edits again?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Keep Locked')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await DBHelper.instance
                  .unlockPeriod(propertyId: _pid, scope: scope, periodKey: key);
              _snack('Unlocked. Edits are allowed again.');
              setState(() {});
            },
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------- Annual close

  Future<void> _annualClose() async {
    setState(() => _busy = true);
    final summary = await DBHelper.instance
        .annualSummary(propertyId: _pid, year: '$_year');
    final locked = await DBHelper.instance.isPeriodLocked(
        propertyId: _pid, scope: 'year', periodKey: '$_year');
    if (!mounted) return;
    setState(() => _busy = false);

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Financial Year $_year'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sumRow('Total Billed', summary['billed'] as double),
            _sumRow('Total Collected', summary['collected'] as double),
            _sumRow('Total Expenses', summary['expenses'] as double),
            _sumRow('Outstanding', summary['outstanding'] as double),
            const Divider(),
            _sumRow('Net Profit', summary['netProfit'] as double, bold: true),
            const SizedBox(height: 10),
            Text(
              locked
                  ? 'This year is locked. Unlock to allow edits to any month '
                      'within $_year.'
                  : 'Closing locks all 12 months of $_year against edits.',
              style: TextStyle(
                  fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close')),
          if (locked)
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await DBHelper.instance.unlockPeriod(
                    propertyId: _pid, scope: 'year', periodKey: '$_year');
                _snack('Year $_year unlocked.');
                setState(() {});
              },
              child: const Text('Unlock Year'),
            )
          else
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _performAnnualClose();
              },
              child: const Text('Back Up & Close Year'),
            ),
        ],
      ),
    );
  }

  Future<void> _performAnnualClose() async {
    setState(() => _busy = true);
    String note = 'Backup skipped (not signed in).';
    try {
      if (DriveBackupService.instance.isSignedIn ||
          await DriveBackupService.instance.trySilentSignIn()) {
        final ok = await DriveBackupService.instance.backup();
        if (ok) {
          await AppSettings.instance.markBackedUpNow();
          note = 'Backed up to Google Drive.';
        }
      }
    } catch (_) {
      note = 'Backup error - year still locked.';
    }
    await DBHelper.instance
        .lockPeriod(propertyId: _pid, scope: 'year', periodKey: '$_year');
    if (!mounted) return;
    setState(() => _busy = false);
    _snack('Year $_year closed & locked. $note');
  }

  Widget _sumRow(String label, double value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w400)),
          Text(Fmt.money(value),
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: bold ? AppColors.gold : null)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Closing & Lock')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ---- Monthly close ----
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Monthly Closing & Lock',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      'Verify all bills and payments are done, back up, and '
                      'lock the month so records can\'t be changed by accident.',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                            onPressed: () => setState(() => _month = DateTime(
                                _month.year, _month.month - 1)),
                            icon: const Icon(Icons.chevron_left,
                                color: AppColors.gold)),
                        Text(Fmt.monthLabel(_monthKey),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.gold)),
                        IconButton(
                            onPressed: () => setState(() => _month = DateTime(
                                _month.year, _month.month + 1)),
                            icon: const Icon(Icons.chevron_right,
                                color: AppColors.gold)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _monthClose,
                        icon: const Icon(Icons.lock_outline),
                        label: const Text('Review & Close Month'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // ---- Annual close ----
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Annual Financial Closing',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      'See the year\'s billed, collected, expenses, '
                      'outstanding and net profit, then lock the whole year.',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                            onPressed: () => setState(() => _year--),
                            icon: const Icon(Icons.chevron_left,
                                color: AppColors.gold)),
                        Text('$_year',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.gold)),
                        IconButton(
                            onPressed: () => setState(() => _year++),
                            icon: const Icon(Icons.chevron_right,
                                color: AppColors.gold)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _annualClose,
                        icon: const Icon(Icons.assessment_outlined),
                        label: const Text('View & Close Year'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 20),
                child: Center(
                    child: CircularProgressIndicator(color: AppColors.gold)),
              ),
          ],
        ),
      ),
    );
  }
}
