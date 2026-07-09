import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/analytics_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import 'maintenance_analytics_screen.dart';

/// Business analytics: property ranking, side-by-side comparison, and
/// smart insights.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  DateTime _month = DateTime.now();
  List<PropertyMetrics> _ranked = const [];
  List<Insight> _insights = const [];
  bool _loading = true;

  String get _monthKey => Fmt.monthKey(_month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final ranked = await AnalyticsService.rankedProperties(_monthKey);
    // Insights for the active property.
    final active =
        await DBHelper.instance.getProperty(AppSettings.instance.activePropertyId);
    final insights = active == null
        ? <Insight>[]
        : await AnalyticsService.insightsFor(active, _monthKey);
    if (!mounted) return;
    setState(() {
      _ranked = ranked;
      _insights = insights;
      _loading = false;
    });
  }

  void _shiftMonth(int d) {
    setState(() => _month = DateTime(_month.year, _month.month + d));
    _load();
  }

  Color _scoreColor(int s) {
    if (s >= 85) return AppColors.success;
    if (s >= 70) return AppColors.gold;
    if (s >= 50) return AppColors.warning;
    return AppColors.danger;
  }

  String _medal(int rank) {
    switch (rank) {
      case 0:
        return '🥇';
      case 1:
        return '🥈';
      case 2:
        return '🥉';
      default:
        return '#${rank + 1}';
    }
  }

  Color _toneColor(InsightTone t) {
    switch (t) {
      case InsightTone.positive:
        return AppColors.success;
      case InsightTone.warning:
        return AppColors.warning;
      case InsightTone.negative:
        return AppColors.danger;
      case InsightTone.neutral:
        return AppColors.textSecondary;
    }
  }

  IconData _toneIcon(InsightTone t) {
    switch (t) {
      case InsightTone.positive:
        return Icons.trending_up;
      case InsightTone.warning:
        return Icons.warning_amber_outlined;
      case InsightTone.negative:
        return Icons.trending_down;
      case InsightTone.neutral:
        return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.build_outlined,
                        color: AppColors.gold),
                    title: const Text('Maintenance Analytics'),
                    subtitle: Text(
                      'Spend by unit, monthly trend, frequent-repair flags.',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const MaintenanceAnalyticsScreen())),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                        onPressed: () => _shiftMonth(-1),
                        icon: const Icon(Icons.chevron_left,
                            color: AppColors.gold)),
                    Text(Fmt.monthLabel(_monthKey),
                        style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 18,
                            fontWeight: FontWeight.w700)),
                    IconButton(
                        onPressed: () => _shiftMonth(1),
                        icon: const Icon(Icons.chevron_right,
                            color: AppColors.gold)),
                  ],
                ),
                const SizedBox(height: 6),

                // ---- Insights (#7) ----
                _sectionTitle('Smart Insights'),
                ..._insights.map((i) => Card(
                      child: ListTile(
                        leading: Icon(_toneIcon(i.tone),
                            color: _toneColor(i.tone)),
                        title: Text(i.title,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(i.detail,
                            style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12)),
                      ),
                    )),
                const SizedBox(height: 20),

                // ---- Ranking (#14 + #9) ----
                if (_ranked.length > 1) ...[
                  _sectionTitle('Property Ranking'),
                  ..._ranked.asMap().entries.map((e) {
                    final rank = e.key;
                    final m = e.value;
                    return Card(
                      child: ListTile(
                        leading: Text(_medal(rank),
                            style: const TextStyle(fontSize: 22)),
                        title: Text(m.property.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${m.healthLabel}  •  Occ ${(m.occupancyRate * 100).round()}%  •  '
                          'Collected ${(m.collectionRate * 100).round()}%  •  Net ${Fmt.money(m.netProfit)}',
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 11),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('${m.healthScore}',
                                style: TextStyle(
                                    color: _scoreColor(m.healthScore),
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800)),
                            Text('/100',
                                style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 10)),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 20),
                ],

                // ---- Comparison table (#6) ----
                _sectionTitle('Property Comparison'),
                _comparisonTable(),
                const SizedBox(height: 20),
              ],
            ),
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(t,
            style: const TextStyle(
                color: AppColors.gold,
                fontSize: 16,
                fontWeight: FontWeight.w700)),
      );

  Widget _comparisonTable() {
    if (_ranked.isEmpty) {
      return Text('No properties yet.',
          style: TextStyle(color: AppColors.textSecondary));
    }
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 40,
          dataRowMinHeight: 40,
          dataRowMaxHeight: 52,
          columns: const [
            DataColumn(label: Text('Property')),
            DataColumn(label: Text('Occ')),
            DataColumn(label: Text('Billed')),
            DataColumn(label: Text('Collected')),
            DataColumn(label: Text('Expenses')),
            DataColumn(label: Text('Outstanding')),
            DataColumn(label: Text('Net')),
            DataColumn(label: Text('Score')),
          ],
          rows: [
            for (final m in _ranked)
              DataRow(cells: [
                DataCell(Text(m.property.name,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
                DataCell(Text('${(m.occupancyRate * 100).round()}%')),
                DataCell(Text(Fmt.money(m.billed))),
                DataCell(Text(Fmt.money(m.collected))),
                DataCell(Text(Fmt.money(m.expenses))),
                DataCell(Text(Fmt.money(m.outstanding))),
                DataCell(Text(Fmt.money(m.netProfit),
                    style: TextStyle(
                        color: m.netProfit >= 0
                            ? AppColors.success
                            : AppColors.danger,
                        fontWeight: FontWeight.w600))),
                DataCell(Text('${m.healthScore}',
                    style: TextStyle(
                        color: _scoreColor(m.healthScore),
                        fontWeight: FontWeight.w800))),
              ]),
          ],
        ),
      ),
    );
  }
}
