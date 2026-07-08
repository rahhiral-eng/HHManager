import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../widgets/format_picker.dart';
import 'bill_detail_screen.dart';
import 'extra_charges_screen.dart';
import 'payment_screen.dart';
import 'reading_entry_screen.dart';
import 'room_form_screen.dart';

enum StepState2 { done, partial, todo }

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
  Bill? _thisMonthBill;

  String get _monthKey => Fmt.monthKey(DateTime.now());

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
    final thisMonth =
        await DBHelper.instance.getBillForRoomMonth(widget.roomId, _monthKey);
    if (!mounted) return;
    setState(() {
      _room = room;
      _bills = bills;
      _payments = payments;
      _history = history;
      _thisMonthBill = thisMonth;
    });
  }

  // ------------------------------------------------------------ actions

  Future<void> _changeTenant() async {
    final room = _room!;

    // Adding a tenant to a vacant room: open the full room form so rent,
    // electricity rate, gas/water, parking, etc. can all be set fresh - they
    // may differ from the previous tenant.
    if (!room.isOccupied) {
      final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => RoomFormScreen(room: room),
      ));
      if (saved == true) _load();
      return;
    }

    final nameC = TextEditingController();
    final phoneC = TextEditingController();

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change Tenant'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '${room.tenantName} will be moved to tenant history.',
                style: TextStyle(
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
            const SizedBox(height: 12),
            Text(
              'To also change rent or unit rates for the new tenant, use '
              '"Edit room" after saving.',
              style: TextStyle(
                  color: AppColors.textSecondary, fontSize: 11),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, 'cancel'),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, 'full'),
              child: const Text('Edit Full Details')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, 'save'),
              child: const Text('Save')),
        ],
      ),
    );

    if (result == 'save' && nameC.text.trim().isNotEmpty) {
      await DBHelper.instance.changeTenant(room, nameC.text, phoneC.text);
      _load();
    } else if (result == 'full') {
      // Swap tenant first, then open the full form to adjust rates.
      if (nameC.text.trim().isNotEmpty) {
        await DBHelper.instance.changeTenant(room, nameC.text, phoneC.text);
      }
      final refreshed = await DBHelper.instance.getRoom(room.id!);
      if (!mounted) return;
      final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => RoomFormScreen(room: refreshed ?? room),
      ));
      if (saved == true || nameC.text.trim().isNotEmpty) _load();
    }
  }

  Future<void> _markVacant() async {
    final room = _room!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark Room Vacant?'),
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
              child: const Text('Mark Vacant')),
        ],
      ),
    );
    if (ok == true) {
      await DBHelper.instance.changeTenant(room, '', '');
      _load();
    }
  }

  Future<void> _meterChange() async {
    final room = _room!;
    // Which meter?
    final meters = <String>['electricity', if (room.hasGas) 'gas', if (room.hasWater) 'water'];
    String meter = 'electricity';
    if (meters.length > 1) {
      final chosen = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Which Meter Was Replaced / Reset?'),
          children: [
            for (final m in meters)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, m),
                child: ListTile(
                  leading: Icon(m == 'gas'
                      ? Icons.local_fire_department_outlined
                      : m == 'water'
                          ? Icons.water_drop_outlined
                          : Icons.bolt_outlined),
                  title: Text(m[0].toUpperCase() + m.substring(1)),
                ),
              ),
          ],
        ),
      );
      if (chosen == null) return;
      meter = chosen;
    }

    final currentBaseline = meter == 'gas'
        ? room.gasReading
        : meter == 'water'
            ? room.waterReading
            : room.lastReading;

    final oldFinalC = TextEditingController();
    final newStartC = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Meter Replaced / Reset'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Current stored reading: ${Fmt.reading(currentBaseline)}',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: oldFinalC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Old meter - final reading'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: newStartC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'New meter - starting reading'),
            ),
            const SizedBox(height: 8),
            Text(
              'Consumption on the old meter since the last bill is carried '
              'into the next bill automatically.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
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

    if (ok == true) {
      final oldFinal = double.tryParse(oldFinalC.text.trim());
      final newStart = double.tryParse(newStartC.text.trim());
      if (oldFinal == null || newStart == null) {
        _snack('Please enter both readings.');
        return;
      }
      await DBHelper.instance.applyMeterChange(
        room: room,
        meter: meter,
        oldFinal: oldFinal,
        newStart: newStart,
      );
      _load();
      _snack('Meter updated. Next bill will count from the new meter.');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Room?'),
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
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  room.isOccupied ? room.tenantName : 'Vacant',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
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

  Future<void> _newReadingGuarded(Room room) async {
    if (_thisMonthBill != null) {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Bill Already Generated'),
          content: Text(
            'A bill for ${Fmt.monthLabel(_monthKey)} has already been '
            'generated for Room ${room.roomNumber} '
            '(${_thisMonthBill!.billNumber}).\n\n'
            'You can view it under the History tab.',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK')),
          ],
        ),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ReadingEntryScreen(room: room)));
    if (!mounted) return;
    await _load();
    // Extra safety: reload again on the next frame in case a nested route
    // (bill detail -> send) committed changes just as we returned.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _paymentReceived(Room room) async {
    final bill = _thisMonthBill;
    if (bill == null) {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('No Bill Yet'),
          content: Text(
            'Generate the bill for ${Fmt.monthLabel(_monthKey)} first, '
            'then record the payment against it.',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK')),
          ],
        ),
      );
      return;
    }
    if (bill.outstanding <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('This month\'s bill is already fully paid.')));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PaymentScreen(bill: bill)));
    _load();
  }

  Future<void> _sendThisMonthBill(Room room) async {
    final bill = _thisMonthBill;
    if (bill == null) {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('No Bill To Send'),
          content: Text(
            'This month\'s bill (${Fmt.monthLabel(_monthKey)}) has not been '
            'generated yet for Room ${room.roomNumber}. Generate it first.',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK')),
          ],
        ),
      );
      return;
    }
    if (bill.status == BillStatus.paid) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Bill already paid - sharing disabled.')));
      return;
    }
    final format = await pickBillFormat(context);
    if (format == null) return;
    await ShareService.sendBill(bill, format);
    _load();
  }

  Widget _overviewTab(Room room) {
    final bill = _thisMonthBill;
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Rent Details',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        Fmt.monthLabel(_monthKey),
                        style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 12,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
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
          onPressed:
              room.isOccupied ? () => _newReadingGuarded(room) : null,
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('New Reading & Generate Bill'),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: room.isOccupied ? () => _sendThisMonthBill(room) : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.send),
            label: const Text('Send Bill On WhatsApp'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed:
                room.isOccupied ? () => _paymentReceived(room) : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.payments_outlined),
            label: const Text('Payment Received'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: room.isOccupied
                ? () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ExtraChargesScreen(room: room)));
                    _load();
                  }
                : null,
            icon: const Icon(Icons.add_card_outlined),
            label: const Text('Extra Charges (Damage / Repair)'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _meterChange,
            icon: const Icon(Icons.build_outlined),
            label: const Text('Meter Replaced / Reset'),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _changeTenant,
                icon: const Icon(Icons.swap_horiz),
                label: Text(room.isOccupied ? 'Change Tenant' : 'Add Tenant'),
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
                  label: const Text('Mark Vacant'),
                ),
              ),
            ],
          ],
        ),
        if (room.isOccupied) ...[
          const SizedBox(height: 18),
          _progressTracker(room, bill),
        ],
      ],
    );
  }

  /// Courier-style progress: Bill Generated -> Bill Sent -> Amount Received.
  Widget _progressTracker(Room room, Bill? bill) {
    final generated = bill != null;
    final sent = bill?.isSent ?? false;
    final paid = bill != null && bill.status == BillStatus.paid;
    final partial = bill != null && bill.status == BillStatus.partial;
    final pending = bill == null ? 0.0 : bill.outstanding;

    String receivedLabel = 'Amount Received';
    if (partial) {
      receivedLabel = 'Amount Received (${Fmt.money(pending)} pending)';
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('This month\'s progress',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                Text(
                  Fmt.monthLabel(_monthKey),
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _step('Bill Generated', generated ? StepState2.done : StepState2.todo),
            _connector(generated),
            _step('Bill Sent', sent ? StepState2.done : StepState2.todo),
            _connector(sent),
            _step(
                receivedLabel,
                paid
                    ? StepState2.done
                    : (partial ? StepState2.partial : StepState2.todo)),
          ],
        ),
      ),
    );
  }

  Widget _step(String label, StepState2 state) {
    late final Color color;
    switch (state) {
      case StepState2.done:
        color = AppColors.success;
        break;
      case StepState2.partial:
        color = AppColors.warning;
        break;
      case StepState2.todo:
        color = AppColors.textSecondary;
        break;
    }
    final filled = state != StepState2.todo;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: filled ? color : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2),
          ),
          child: Icon(
            state == StepState2.done
                ? Icons.check
                : (state == StepState2.partial
                    ? Icons.remove
                    : Icons.circle),
            size: filled ? 16 : 8,
            color: filled ? Colors.white : AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: filled ? AppColors.textPrimary : AppColors.textSecondary,
              fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }

  Widget _connector(bool done) {
    return Padding(
      padding: const EdgeInsets.only(left: 13),
      child: Container(
        width: 2,
        height: 22,
        color: done ? AppColors.success : AppColors.cardBorder,
      ),
    );
  }


  Widget _historyTab() {
    if (_bills.isEmpty) {
      return Center(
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
      return Center(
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
                  style: TextStyle(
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
                Text(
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
                  Text('No tenant history yet.',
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
                        style: TextStyle(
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
                style: TextStyle(color: AppColors.textSecondary)),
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
              TextStyle(color: AppColors.textSecondary, fontSize: 12),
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
