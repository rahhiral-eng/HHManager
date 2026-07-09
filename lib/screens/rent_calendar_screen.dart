import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// Feature 13 - Rent Collection Calendar. A month grid giving the owner a
/// daily operational view: bills generated, payments received, agreement
/// renewals due, all in one place. Tap a day to see its events.
class RentCalendarScreen extends StatefulWidget {
  const RentCalendarScreen({super.key});

  @override
  State<RentCalendarScreen> createState() => _RentCalendarScreenState();
}

class _CalEvent {
  final String label;
  final String kind; // 'bill' | 'payment' | 'renewal'
  const _CalEvent(this.label, this.kind);
}

class _RentCalendarScreenState extends State<RentCalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool _loading = true;
  // day-of-month -> events
  Map<int, List<_CalEvent>> _events = {};
  int _selectedDay = DateTime.now().day;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _monthKey => Fmt.monthKey(_month);

  Future<void> _load() async {
    setState(() => _loading = true);
    final pid = AppSettings.instance.activePropertyId;
    final events = <int, List<_CalEvent>>{};

    void add(int day, _CalEvent e) {
      events.putIfAbsent(day, () => []).add(e);
    }

    // Bills generated this month (by billDate).
    final bills = await DBHelper.instance
        .getBillsForMonth(_monthKey, propertyId: pid);
    for (final b in bills) {
      final d = DateTime.tryParse(b.billDate);
      if (d != null && d.year == _month.year && d.month == _month.month) {
        add(d.day, _CalEvent('Bill: Room ${b.roomNumber} (${b.status})', 'bill'));
      }
    }

    // Payments received this month (by paymentDate).
    final payments = await DBHelper.instance
        .getPaymentsForMonth(_monthKey, propertyId: pid);
    final rooms = await DBHelper.instance.getRooms(propertyId: pid);
    final roomById = {for (final r in rooms) r.id: r};
    for (final p in payments) {
      final d = DateTime.tryParse(p.paymentDate);
      if (d != null && d.year == _month.year && d.month == _month.month) {
        final rn = roomById[p.roomId]?.roomNumber ?? '';
        add(d.day,
            _CalEvent('Payment: ${Fmt.money(p.amount)} (Room $rn)', 'payment'));
      }
    }

    // Agreement renewals (end dates) falling in this month.
    final agreements = await DBHelper.instance.getAgreements(propertyId: pid);
    for (final a in agreements) {
      final d = DateTime.tryParse(a.endDate);
      if (d != null && d.year == _month.year && d.month == _month.month) {
        add(d.day, _CalEvent('Agreement renewal: ${a.tenantName}', 'renewal'));
      }
    }

    if (!mounted) return;
    setState(() {
      _events = events;
      _loading = false;
    });
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selectedDay = 1;
    });
    _load();
  }

  Color _dotColor(String kind) {
    switch (kind) {
      case 'payment':
        return AppColors.success;
      case 'renewal':
        return AppColors.warning;
      case 'bill':
      default:
        return AppColors.gold;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rent Collection Calendar')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : Column(
              children: [
                _monthHeader(),
                _weekdayRow(),
                _grid(),
                const Divider(height: 1),
                Expanded(child: _dayDetail()),
              ],
            ),
    );
  }

  Widget _monthHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
              onPressed: () => _shiftMonth(-1),
              icon: const Icon(Icons.chevron_left, color: AppColors.gold)),
          Text(Fmt.monthLabel(_monthKey),
              style: const TextStyle(
                  color: AppColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
          IconButton(
              onPressed: () => _shiftMonth(1),
              icon: const Icon(Icons.chevron_right, color: AppColors.gold)),
        ],
      ),
    );
  }

  Widget _weekdayRow() {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Row(
      children: [
        for (final d in days)
          Expanded(
            child: Center(
              child: Text(d,
                  style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ),
          ),
      ],
    );
  }

  Widget _grid() {
    final first = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    // Monday = 1 ... Sunday = 7; leading blanks before day 1.
    final leading = first.weekday - 1;
    final cells = <Widget>[];
    for (int i = 0; i < leading; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (int day = 1; day <= daysInMonth; day++) {
      final evs = _events[day] ?? const [];
      final selected = day == _selectedDay;
      cells.add(GestureDetector(
        onTap: () => setState(() => _selectedDay = day),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: selected ? AppColors.gold.withOpacity(0.18) : null,
            borderRadius: BorderRadius.circular(8),
            border: selected
                ? Border.all(color: AppColors.gold)
                : Border.all(color: Colors.transparent),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('$day', style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 3),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final k in evs.map((e) => e.kind).toSet().take(3))
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                          color: _dotColor(k), shape: BoxShape.circle),
                    ),
                ],
              ),
            ],
          ),
        ),
      ));
    }
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.1,
      children: cells,
    );
  }

  Widget _dayDetail() {
    final evs = _events[_selectedDay] ?? const [];
    if (evs.isEmpty) {
      return Center(
        child: Text('Nothing scheduled on ${_selectedDay} ${Fmt.monthLabel(_monthKey)}.',
            style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final e in evs)
          ListTile(
            dense: true,
            leading: Icon(
              e.kind == 'payment'
                  ? Icons.payments_outlined
                  : e.kind == 'renewal'
                      ? Icons.event_repeat_outlined
                      : Icons.receipt_long_outlined,
              color: _dotColor(e.kind),
            ),
            title: Text(e.label),
          ),
      ],
    );
  }
}
