import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../services/settings_service.dart';
import '../models/models.dart';
import '../services/share_service.dart';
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
  bool _loading = true;

  String get _monthKey => Fmt.monthKey(_month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final bills = await DBHelper.instance.getBillsForMonth(_monthKey, propertyId: AppSettings.instance.activePropertyId);
    final payments = await DBHelper.instance.getPaymentsForMonth(_monthKey);
    if (!mounted) return;
    setState(() {
      _bills = bills;
      _payments = payments;
      _loading = false;
    });
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load();
  }

  Future<void> _downloadCurrentMonth() async {
    final bills = await DBHelper.instance.getBillsForMonth(_monthKey, propertyId: AppSettings.instance.activePropertyId);
    if (bills.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('No bills for ${Fmt.monthLabel(_monthKey)} to download.')));
      return;
    }
    await ShareService.shareCombinedBills(bills, Fmt.monthLabel(_monthKey));
  }

  Future<void> _downloadLastMonths(int months) async {
    final bills = await DBHelper.instance.getBillsLastMonths(months, propertyId: AppSettings.instance.activePropertyId);
    if (bills.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No bills in the selected period to download.')));
      return;
    }
    await ShareService.shareCombinedBills(bills, 'Last $months months');
  }

  Widget _downloadCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Download all bills (PDF)',
              style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'One PDF with every room\'s bill. Save to Drive or share.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _downloadCurrentMonth,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text('${Fmt.monthLabel(_monthKey)} - all rooms'),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _downloadLastMonths(3),
                  child: const Text('3 months'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _downloadLastMonths(6),
                  child: const Text('6 months'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _downloadLastMonths(12),
                  child: const Text('12 months'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final billed = _bills.fold<double>(0, (s, b) => s + b.totalDue);
    final electricity =
        _bills.fold<double>(0, (s, b) => s + b.electricityCharge);
    final gas = _bills.fold<double>(0, (s, b) => s + b.gasCharge);
    final water = _bills.fold<double>(0, (s, b) => s + b.waterCharge);
    final collected = _payments.fold<double>(0, (s, p) => s + p.amount);
    // #9 - outstanding for the SELECTED month: sum of this month's bills that
    // aren't fully paid (their remaining amount).
    final monthOutstanding =
        _bills.fold<double>(0, (s, b) => s + b.outstanding);
    final unpaidThisMonth =
        _bills.where((b) => b.status != BillStatus.paid).toList();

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
                        label: 'Billed This Month',
                        value: Fmt.money(billed),
                        icon: Icons.receipt_long_outlined),
                    StatCard(
                        label: 'Collected This Month',
                        value: Fmt.money(collected),
                        icon: Icons.savings_outlined,
                        valueColor: AppColors.success),
                    StatCard(
                        label: 'Electricity Charges',
                        value: Fmt.money(electricity),
                        icon: Icons.bolt_outlined),
                    StatCard(
                        label: 'Gas Charges',
                        value: Fmt.money(gas),
                        icon: Icons.local_fire_department_outlined),
                    StatCard(
                        label: 'Water Charges',
                        value: Fmt.money(water),
                        icon: Icons.water_drop_outlined),
                    StatCard(
                        label: 'Outstanding This Month',
                        value: Fmt.money(monthOutstanding),
                        icon: Icons.hourglass_bottom_outlined,
                        valueColor: AppColors.warning),
                  ],
                ),
                const SizedBox(height: 20),
                _downloadCard(),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text('Unpaid For ${Fmt.monthLabel(_monthKey)}',
                      style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 6),
                if (unpaidThisMonth.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Nothing Pending For This Month!',
                        style: TextStyle(color: AppColors.success)),
                  )
                else
                  ...unpaidThisMonth.map(
                    (b) => Card(
                      child: ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          backgroundColor: AppColors.background,
                          child: Text(b.roomNumber,
                              style: const TextStyle(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13)),
                        ),
                        title: Text(
                            b.tenantName.isEmpty ? 'Vacant' : b.tenantName),
                        subtitle: Text(
                          b.status == BillStatus.partial
                              ? 'Partially paid'
                              : 'Unpaid',
                          style: TextStyle(
                              color: b.status == BillStatus.partial
                                  ? AppColors.warning
                                  : AppColors.danger,
                              fontSize: 11),
                        ),
                        trailing: Text(
                          Fmt.money(b.outstanding),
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
                  Padding(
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
                          style: TextStyle(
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
