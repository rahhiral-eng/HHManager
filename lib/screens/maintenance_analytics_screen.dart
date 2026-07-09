import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// Feature 12 - Maintenance Analytics. Analyses Maintenance/Repair expenses
/// for the active property: total spend, month-by-month trend, and a per-unit
/// breakdown that flags units needing frequent repairs.
class MaintenanceAnalyticsScreen extends StatefulWidget {
  const MaintenanceAnalyticsScreen({super.key});

  @override
  State<MaintenanceAnalyticsScreen> createState() =>
      _MaintenanceAnalyticsScreenState();
}

class _MaintenanceAnalyticsScreenState
    extends State<MaintenanceAnalyticsScreen> {
  bool _loading = true;
  double _total = 0;
  Map<String, double> _byMonth = const {};
  List<Map<String, dynamic>> _byUnit = const [];
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final pid = AppSettings.instance.activePropertyId;
    final list = await DBHelper.instance.getMaintenanceExpenses(propertyId: pid);
    final byMonth = await DBHelper.instance.maintenanceByMonth(propertyId: pid);
    final byUnit = await DBHelper.instance.maintenanceByUnit(propertyId: pid);
    if (!mounted) return;
    setState(() {
      _total = list.fold<double>(0, (s, e) => s + e.amount);
      _count = list.length;
      _byMonth = byMonth;
      _byUnit = byUnit;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Maintenance Analytics')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : _count == 0
              ? _empty()
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _summaryCard(),
                    const SizedBox(height: 14),
                    _monthlyTrendCard(),
                    const SizedBox(height: 14),
                    _byUnitCard(),
                  ],
                ),
    );
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.build_outlined,
                size: 64, color: AppColors.gold.withOpacity(0.7)),
            const SizedBox(height: 16),
            const Text('No Maintenance Data Yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'Add expenses with the category "Maintenance" or "Repair" (and '
              'tag a unit if it applies) to see analytics here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total Maintenance & Repair',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(Fmt.money(_total),
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.gold)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('$_count',
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.w800)),
                Text('entries',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _monthlyTrendCard() {
    final entries = _byMonth.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    final shown = entries.take(12).toList();
    final maxVal = shown.isEmpty
        ? 1.0
        : shown.map((e) => e.value).reduce((a, b) => a > b ? a : b);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Monthly Trend',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            for (final e in shown) ...[
              Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(_prettyMonth(e.key),
                        style: const TextStyle(fontSize: 12)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: maxVal == 0 ? 0 : e.value / maxVal,
                        minHeight: 12,
                        backgroundColor: AppColors.cardBorder,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 74,
                    child: Text(Fmt.money(e.value),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  Widget _byUnitCard() {
    // "Frequent repair" flag: 3+ maintenance entries on a specific unit.
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('By Unit',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'Units with the most maintenance spend. A unit with 3 or more '
              'entries is flagged as needing frequent repairs.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
            const SizedBox(height: 12),
            for (final u in _byUnit) _unitRow(u),
          ],
        ),
      ),
    );
  }

  Widget _unitRow(Map<String, dynamic> u) {
    final count = u['count'] as int;
    final frequent = (u['roomId'] as int) != 0 && count >= 3;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(u['label'] as String,
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    if (frequent) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('Frequent repairs',
                            style: TextStyle(
                                color: AppColors.danger,
                                fontSize: 10,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ],
                ),
                Text('$count ${count == 1 ? 'entry' : 'entries'}',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          Text(Fmt.money(u['total'] as double),
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  String _prettyMonth(String key) {
    // key = yyyy-MM
    final parts = key.split('-');
    if (parts.length != 2) return key;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final m = int.tryParse(parts[1]) ?? 0;
    final name = (m >= 1 && m <= 12) ? months[m - 1] : parts[1];
    return '$name ${parts[0].substring(parts[0].length - 2)}';
  }
}
