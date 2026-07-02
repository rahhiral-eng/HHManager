import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/stat_card.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DateTime _month = DateTime.now();
  List<Bill> _bills = const [];
  List<Payment> _payments = const [];
  List<Room> _pendingRooms = const [];
  bool _loading = true;

  String get _monthKey => Fmt.monthKey(_month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final bills = await DBHelper.instance.getBillsForMonth(_monthKey);
    final payments = await DBHelper.instance.getPaymentsForMonth(_monthKey);
    final rooms = await DBHelper.instance.getRooms();
    if (!mounted) return;
    setState(() {
      _bills = bills;
      _payments = payments;
      _pendingRooms = rooms.where((r) => r.balance > 0).toList();
      _loading = false;
    });
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final billed = _bills.fold<double>(0, (s, b) => s + b.totalDue);
    final electricity =
        _bills.fold<double>(0, (s, b) => s + b.electricityCharge);
    final collected = _payments.fold<double>(0, (s, p) => s + p.amount);
    final pendingTotal =
        _pendingRooms.fold<double>(0, (s, r) => s + r.balance);

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                        onPressed: () => _shiftMonth(-1),
                        icon: const Icon(Icons.chevron_left,
                            color: AppColors.gold)),
                    Text(
                      Fmt.monthLabel(_monthKey),
                      style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 18,
                          fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                        onPressed: () => _shiftMonth(1),
                        icon: const Icon(Icons.chevron_right,
                            color: AppColors.gold)),
                  ],
                ),
                const SizedBox(height: 6),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.8,
                  children: [
                    StatCard(
                        label: 'Billed this month',
                        value: Fmt.money(billed),
                        icon: Icons.receipt_long_outlined),
                    StatCard(
                        label: 'Collected this month',
                        value: Fmt.money(collected),
                        icon: Icons.savings_outlined,
                        valueColor: AppColors.success),
                    StatCard(
                        label: 'Electricity charges',
                        value: Fmt.money(electricity),
                        icon: Icons.bolt_outlined),
                    StatCard(
                        label: 'Total outstanding',
                        value: Fmt.money(pendingTotal),
                        icon: Icons.hourglass_bottom_outlined,
                        valueColor: AppColors.warning),
                  ],
                ),
                const SizedBox(height: 20),
                const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Text('Pending rent (all months)',
                      style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 6),
                if (_pendingRooms.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Nothing pending. All rent collected!',
                        style: TextStyle(color: AppColors.success)),
                  )
                else
                  ..._pendingRooms.map(
                    (r) => Card(
                      child: ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          backgroundColor: AppColors.background,
                          child: Text(r.roomNumber,
                              style: const TextStyle(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13)),
                        ),
                        title: Text(
                            r.tenantName.isEmpty ? 'Vacant' : r.tenantName),
                        trailing: Text(
                          Fmt.money(r.balance),
                          style: const TextStyle(
                              color: AppColors.warning,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Text('Bills generated this month',
                      style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 6),
                if (_bills.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('No bills generated in this month.',
                        style: TextStyle(color: AppColors.textSecondary)),
                  )
                else
                  ..._bills.map(
                    (b) => Card(
                      child: ListTile(
                        dense: true,
                        title: Text(
                            'Room ${b.roomNumber}  •  ${b.tenantName}'),
                        subtitle: Text(
                          '${b.billNumber}  •  Total ${Fmt.money(b.totalDue)}',
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12),
                        ),
                        trailing: Text(
                          b.status.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: b.status == BillStatus.paid
                                ? AppColors.success
                                : (b.status == BillStatus.partial
                                    ? AppColors.warning
                                    : AppColors.danger),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
