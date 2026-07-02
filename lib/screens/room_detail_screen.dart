import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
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
  List<TenantHistory> _history = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final room = await DBHelper.instance.getRoom(widget.roomId);
    final bills = await DBHelper.instance.getBillsForRoom(widget.roomId);
    final history = await DBHelper.instance.getTenantHistory(widget.roomId);
    if (!mounted) return;
    setState(() {
      _room = room;
      _bills = bills;
      _history = history;
    });
  }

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
              decoration: const InputDecoration(
                  labelText: 'New tenant name (empty = mark vacant)'),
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

    if (result == true) {
      await DBHelper.instance
          .changeTenant(room, nameC.text, phoneC.text);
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

  @override
  Widget build(BuildContext context) {
    final room = _room;
    if (room == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.gold)),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Room ${room.roomNumber}'),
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
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _infoCard(room),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: room.isOccupied
                      ? () async {
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => ReadingEntryScreen(room: room)));
                          _load();
                        }
                      : null,
                  icon: const Icon(Icons.speed_outlined),
                  label: const Text('New reading & bill'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _changeTenant,
                  icon: const Icon(Icons.swap_horiz),
                  label: Text(room.isOccupied ? 'Change tenant' : 'Add tenant'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text('Bills',
              style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
          if (_bills.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No bills generated yet.',
                  style: TextStyle(color: AppColors.textSecondary)),
            )
          else
            ..._bills.map(_billTile),
          const SizedBox(height: 20),
          const Text('Tenant history',
              style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
          if (_history.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No tenant history yet.',
                  style: TextStyle(color: AppColors.textSecondary)),
            )
          else
            ..._history.map(
              (h) => ListTile(
                dense: true,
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
    );
  }

  Widget _infoCard(Room room) {
    final hasDue = room.balance > 0;
    return Column(
      children: [
        // Gold header, like the mockup
        Container(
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: hasDue ? AppColors.danger : AppColors.success,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  hasDue ? 'DUE' : 'CLEAR',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (room.tenantPhone.isNotEmpty)
                  _row('Phone', room.tenantPhone),
                _row('Basic rent', Fmt.money(room.basicRent)),
                _row('Last meter reading', Fmt.reading(room.lastReading)),
                if (room.securityDeposit > 0)
                  _row('Security deposit', Fmt.money(room.securityDeposit)),
                _row(
                  'Outstanding balance',
                  Fmt.money(room.balance),
                  valueColor:
                      room.balance > 0 ? AppColors.warning : AppColors.success,
                ),
                if (room.notes.isNotEmpty) _row('Notes', room.notes),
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
            width: 150,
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
