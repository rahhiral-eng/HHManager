import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import 'bill_detail_screen.dart';
import 'reading_entry_screen.dart';
import 'room_form_screen.dart';

class RoomDetailScreen extends StatefulWidget {
  final int roomId;
  const RoomDetailScreen({super.key, required this.roomId});

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  Room? _room;
  List<Bill> _bills = const [];
  List<Payment> _payments = const [];
  List<TenantHistory> _history = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final room = await DBHelper.instance.getRoom(widget.roomId);
    final bills = await DBHelper.instance.getBillsForRoom(widget.roomId);
    final payments =
        await DBHelper.instance.getPaymentsForRoom(widget.roomId);
    final history = await DBHelper.instance.getTenantHistory(widget.roomId);
    if (!mounted) return;
    setState(() {
      _room = room;
      _bills = bills;
      _payments = payments;
      _history = history;
    });
  }

  // ------------------------------------------------------------ actions

  Future<void> _changeTenant() async {
    final room = _room!;
    final nameC = TextEditingController();
    final phoneC = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(room.isOccupied ? 'Change tenant' : 'Add tenant'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (room.isOccupied)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '${room.tenantName} will be moved to tenant history.',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 13),
                ),
              ),
            TextField(
              controller: nameC,
              decoration: const InputDecoration(labelText: 'New tenant name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneC,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save')),
        ],
      ),
    );

    if (result == true && nameC.text.trim().isNotEmpty) {
      await DBHelper.instance.changeTenant(room, nameC.text, phoneC.text);
      _load();
    }
  }

  Future<void> _markVacant() async {
    final room = _room!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark room vacant?'),
        content: Text(
          '${room.tenantName} will be moved to tenant history and the room '
          'will be marked vacant.'
          '${room.balance > 0 ? '\n\nNote: this room still has an outstanding balance of ${Fmt.money(room.balance)}.' : ''}',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Mark vacant')),
        ],
      ),
    );
    if (ok == true) {
      await DBHelper.instance.changeTenant(room, '', '');
      _load();
    }
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete room?'),
        content: const Text(
            'This removes the room with all its bills, payments and tenant history. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await DBHelper.instance.deleteRoom(widget.roomId);
      if (!mounted) return;
      Navigator.of(context).pop();
    }
  }

  Future<void> _shareStatement(int months) async {
    final room = _room!;
    final now = DateTime.now();
    final cutoff = Fmt.monthKey(DateTime(now.year, now.month - months + 1));
    final bills = _bills
        .where((b) => b.monthKey.compareTo(cutoff) >= 0)
        .toList()
      ..sort((a, b) => a.monthKey.compareTo(b.monthKey));
    if (bills.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No bills in the selected period yet.')));
      return;
    }
    final billIds = bills.map((b) => b.id).toSet();
    final payments =
        _payments.where((p) => billIds.contains(p.billId)).toList()
          ..sort((a, b) => a.paymentDate.compareTo(b.paymentDate));
    await ShareService.shareStatement(
        room: room, bills: bills, payments: payments, months: months);
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final room = _room;
    if (room == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.gold)),
      );
    }

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Room Details'),
          actions: [
            IconButton(
              tooltip: 'Edit room',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => RoomFormScreen(room: room)));
                _load();
              },
            ),
            IconButton(
              tooltip: 'Delete room',
              icon: const Icon(Icons.delete_outline),
              onPressed: _confirmDelete,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child: _goldHeader(room),
            ),
            TabBar(
              labelColor: AppColors.gold,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.gold,
              dividerColor: AppColors.cardBorder,
              tabs: const [
                Tab(text: 'Overview'),
                Tab(text: 'History'),
                Tab(text: 'Payments'),
                Tab(text: 'Profile'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _overviewTab(room),
                  _historyTab(),
                  _paymentsTab(),
                  _profileTab(room),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _goldHeader(Room room) {
    final hasDue = room.balance > 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.goldLight, AppColors.gold],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Room ${room.roomNumber}',
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  room.isOccupied ? room.tenantName : 'Vacant',
                  style: TextStyle(
                    color: Colors.black.withOpacity(0.75),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: !room.isOccupied
                  ? Colors.black54
                  : (hasDue ? AppColors.danger : AppColors.success),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              !room.isOccupied ? 'VACANT' : (hasDue ? 'DUE' : 'CLEAR'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _overviewTab(Room room) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Rent Details',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 8),
                _row('Basic rent', Fmt.money(room.basicRent)),
                _row('Last meter reading', Fmt.reading(room.lastReading)),
                _row(
                  'Outstanding balance',
                  Fmt.money(room.balance),
                  valueColor: room.balance > 0
                      ? AppColors.warning
                      : AppColors.success,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: room.isOccupied
              ? () async {
                  await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ReadingEntryScreen(room: room)));
                  _load();
                }
              : null,
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('New reading & generate bill'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _changeTenant,
                icon: const Icon(Icons.swap_horiz),
                label: Text(room.isOccupied ? 'Change tenant' : 'Add tenant'),
              ),
            ),
            if (room.isOccupied) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _markVacant,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                  ),
                  icon: const Icon(Icons.door_front_door_outlined),
                  label: const Text('Mark vacant'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _historyTab() {
    if (_bills.isEmpty) {
      return const Center(
        child: Text('No bills generated yet.',
            style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(14),
      children: _bills.map(_billTile).toList(),
    );
  }

  Widget _paymentsTab() {
    if (_payments.isEmpty) {
      return const Center(
        child: Text('No payments recorded yet.',
            style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(14),
      children: _payments
          .map(
            (p) => Card(
              margin: const EdgeInsets.symmetric(vertical: 5),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(Icons.check_circle, color: AppColors.success),
                title: Text('${Fmt.money(p.amount)}  •  ${p.mode}'),
                subtitle: Text(
                  '${Fmt.date(DateTime.parse(p.paymentDate))}'
                  '${p.remarks.isNotEmpty ? '  •  ${p.remarks}' : ''}',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _profileTab(Room room) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Tenant Profile',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 8),
                _row('Name', room.isOccupied ? room.tenantName : 'Vacant'),
                if (room.tenantPhone.isNotEmpty)
                  _row('Phone', room.tenantPhone),
                if (room.securityDeposit > 0)
                  _row('Security deposit', Fmt.money(room.securityDeposit)),
                if (room.notes.isNotEmpty) _row('Notes', room.notes),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Share statement (PDF)',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 4),
                const Text(
                  'Bills and payments for this room over a period.',
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _shareStatement(3),
                        child: const Text('3 months'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _shareStatement(6),
                        child: const Text('6 months'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _shareStatement(12),
                        child: const Text('12 months'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Tenant history',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 6),
                if (_history.isEmpty)
                  const Text('No tenant history yet.',
                      style: TextStyle(color: AppColors.textSecondary))
                else
                  ..._history.map(
                    (h) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        h.endDate.isEmpty ? Icons.person : Icons.history,
                        color: h.endDate.isEmpty
                            ? AppColors.gold
                            : AppColors.textSecondary,
                      ),
                      title: Text(h.tenantName),
                      subtitle: Text(
                        h.endDate.isEmpty
                            ? 'Since ${Fmt.date(DateTime.parse(h.startDate))} (current)'
                            : '${Fmt.date(DateTime.parse(h.startDate))} - ${Fmt.date(DateTime.parse(h.endDate))}',
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: Text(label,
                style: const TextStyle(color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                  color: valueColor ?? AppColors.textPrimary,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _billTile(Bill bill) {
    Color color;
    switch (bill.status) {
      case BillStatus.paid:
        color = AppColors.success;
        break;
      case BillStatus.partial:
        color = AppColors.warning;
        break;
      default:
        color = AppColors.danger;
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: ListTile(
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => BillDetailScreen(billId: bill.id!)));
          _load();
        },
        title: Text('${Fmt.monthLabel(bill.monthKey)}  •  ${bill.billNumber}'),
        subtitle: Text(
          'Total ${Fmt.money(bill.totalDue)}  •  Paid ${Fmt.money(bill.amountPaid)}',
          style:
              const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            bill.status.toUpperCase(),
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
