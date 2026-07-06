import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/settings_service.dart';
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
  double _expensesTotal = 0;
  bool _loading = true;

  // null => All Properties; otherwise the active property id.
  bool _allProperties = false;
  String _filter = 'all'; // all | paid | pending | partial

  String get _monthKey => Fmt.monthKey(_month);
  int? get _scopeId =>
      _allProperties ? null : AppSettings.instance.activePropertyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final bills =
        await DBHelper.instance.getBillsForMonth(_monthKey, propertyId: _scopeId);
    final payments = await DBHelper.instance
        .getPaymentsForMonth(_monthKey, propertyId: _scopeId);
    final expenses = await DBHelper.instance
        .expensesTotalForMonth(_monthKey, propertyId: _scopeId);
    if (!mounted) return;
    setState(() {
      _bills = bills;
      _payments = payments;
      _expensesTotal = expenses;
      _loading = false;
    });
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load();
  }

  Future<void> _pickScope() async {
    final props = await DBHelper.instance.getProperties();
    final activeId = AppSettings.instance.activePropertyId;
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Report Scope',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.gold,
                child: Icon(Icons.apartment, color: Colors.black, size: 18),
              ),
              title: const Text('All Properties'),
              trailing: _allProperties
                  ? const Icon(Icons.check, color: AppColors.success)
                  : null,
              onTap: () {
                Navigator.pop(context);
                setState(() => _allProperties = true);
                _load();
              },
            ),
            for (final p in props)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: (!_allProperties && p.id == activeId)
                      ? AppColors.gold
                      : AppColors.background,
                  child: Text(p.prefix,
                      style: TextStyle(
                          color: (!_allProperties && p.id == activeId)
                              ? Colors.black
                              : AppColors.gold,
                          fontWeight: FontWeight.w800,
                          fontSize: 12)),
                ),
                title: Text(p.name),
                trailing: (!_allProperties && p.id == activeId)
                    ? const Icon(Icons.check, color: AppColors.success)
                    : null,
                onTap: () async {
                  Navigator.pop(context);
                  await AppSettings.instance.switchProperty(p.id!);
                  setState(() => _allProperties = false);
                  _load();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadCurrentMonth() async {
    final bills =
        await DBHelper.instance.getBillsForMonth(_monthKey, propertyId: _scopeId);
    if (bills.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('No bills for ${Fmt.monthLabel(_monthKey)} to download.')));
      return;
    }
    final label = _allProperties
        ? '${Fmt.monthLabel(_monthKey)} - All Properties'
        : Fmt.monthLabel(_monthKey);
    await ShareService.shareCombinedBills(bills, label);
  }

  Future<void> _downloadLastMonths(int months) async {
    final bills = await DBHelper.instance
        .getBillsLastMonths(months, propertyId: _scopeId);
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
          const Text('Download All Bills (PDF)',
              style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            _allProperties
                ? 'One PDF with every room\'s bill across all properties.'
                : 'One PDF with every room\'s bill for this property.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _downloadCurrentMonth,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text('${Fmt.monthLabel(_monthKey)} - All Rooms'),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _downloadLastMonths(3),
                  child: const Text('3 Months'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _downloadLastMonths(6),
                  child: const Text('6 Months'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _downloadLastMonths(12),
                  child: const Text('12 Months'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) => status == BillStatus.paid
      ? AppColors.success
      : (status == BillStatus.partial ? AppColors.warning : AppColors.danger);

  @override
  Widget build(BuildContext context) {
    final billed = _bills.fold<double>(0, (s, b) => s + b.totalDue);
    final electricity =
        _bills.fold<double>(0, (s, b) => s + b.electricityCharge);
    final gas = _bills.fold<double>(0, (s, b) => s + b.gasCharge);
    final water = _bills.fold<double>(0, (s, b) => s + b.waterCharge);
    final collected = _payments.fold<double>(0, (s, p) => s + p.amount);
    final monthOutstanding =
        _bills.fold<double>(0, (s, b) => s + b.outstanding);

    final filtered = _filter == 'all'
        ? _bills
        : _bills.where((b) => b.status == _filter).toList();

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: _pickScope,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  _allProperties
                      ? 'All Properties'
                      : AppSettings.instance.businessName,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.arrow_drop_down, color: AppColors.gold),
            ],
          ),
        ),
      ),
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
                        label: 'Expenses',
                        value: Fmt.money(_expensesTotal),
                        icon: Icons.account_balance_wallet_outlined,
                        valueColor: AppColors.danger),
                    StatCard(
                        label: 'Outstanding This Month',
                        value: Fmt.money(monthOutstanding),
                        icon: Icons.hourglass_bottom_outlined,
                        valueColor: AppColors.warning),
                    StatCard(
                        label: 'Net (Collected - Expenses)',
                        value: Fmt.money(collected - _expensesTotal),
                        icon: Icons.balance_outlined,
                        valueColor: (collected - _expensesTotal) >= 0
                            ? AppColors.success
                            : AppColors.danger),
                  ],
                ),
                const SizedBox(height: 20),
                _downloadCard(),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Bills This Month',
                        style: TextStyle(
                            color: AppColors.gold,
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                    DropdownButton<String>(
                      value: _filter,
                      dropdownColor: AppColors.card,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 'all', child: Text('All')),
                        DropdownMenuItem(
                            value: BillStatus.paid, child: Text('Paid')),
                        DropdownMenuItem(
                            value: BillStatus.pending,
                            child: Text('Pending')),
                        DropdownMenuItem(
                            value: BillStatus.partial,
                            child: Text('Partial')),
                      ],
                      onChanged: (v) =>
                          setState(() => _filter = v ?? 'all'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('No bills match this filter.',
                        style: TextStyle(color: AppColors.textSecondary)),
                  )
                else
                  ...filtered.map(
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
                          _allProperties && b.bizName.isNotEmpty
                              ? '${b.bizName}  •  Total ${Fmt.money(b.totalDue)}'
                              : '${b.billNumber}  •  Total ${Fmt.money(b.totalDue)}',
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 12),
                        ),
                        trailing: Text(
                          b.status.toUpperCase(),
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _statusColor(b.status)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
