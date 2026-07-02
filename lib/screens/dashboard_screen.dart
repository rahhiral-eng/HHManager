import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/stat_card.dart';
import 'reading_entry_screen.dart';
import 'room_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, double> _stats = const {};
  List<Room> _rooms = const [];
  Map<int, Bill> _monthBills = const {};
  bool _loading = true;

  String get _monthKey => Fmt.monthKey(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final stats = await DBHelper.instance.dashboardStats(_monthKey);
    final rooms = await DBHelper.instance.getRooms();
    final bills = await DBHelper.instance.getBillsForMonth(_monthKey);
    final byRoom = <int, Bill>{for (final b in bills) b.roomId: b};
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _rooms = rooms;
      _monthBills = byRoom;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(Property.name)),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : RefreshIndicator(
              color: AppColors.gold,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _statGrid(),
                  const SizedBox(height: 18),
                  Text(
                    Fmt.monthLabel(_monthKey),
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Monthly workspace',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  if (_rooms.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Text(
                          'No rooms yet. Add rooms from the Rooms tab.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    )
                  else
                    ..._rooms.map(_roomTile),
                ],
              ),
            ),
    );
  }

  Widget _statGrid() {
    double s(String k) => _stats[k] ?? 0;
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.1,
      children: [
        StatCard(
            label: 'Rooms',
            value: s('totalRooms').toInt().toString(),
            icon: Icons.meeting_room_outlined),
        StatCard(
            label: 'Occupied',
            value: s('occupied').toInt().toString(),
            icon: Icons.person_outline),
        StatCard(
            label: 'Vacant',
            value: s('vacant').toInt().toString(),
            icon: Icons.door_front_door_outlined),
        StatCard(
            label: 'Expected',
            value: Fmt.money(s('expected')),
            icon: Icons.request_quote_outlined),
        StatCard(
            label: 'Collected',
            value: Fmt.money(s('collected')),
            icon: Icons.savings_outlined,
            valueColor: AppColors.success),
        StatCard(
            label: 'Pending',
            value: Fmt.money(s('pending')),
            icon: Icons.hourglass_bottom_outlined,
            valueColor: AppColors.warning),
      ],
    );
  }

  Widget _roomTile(Room room) {
    final bill = room.id == null ? null : _monthBills[room.id];

    String statusText;
    Color statusColor;
    if (!room.isOccupied) {
      statusText = 'Vacant';
      statusColor = AppColors.textSecondary;
    } else if (bill == null) {
      statusText = 'Reading pending';
      statusColor = AppColors.warning;
    } else if (bill.status == BillStatus.paid) {
      statusText = 'Paid';
      statusColor = AppColors.success;
    } else if (bill.status == BillStatus.partial) {
      statusText = 'Partially paid';
      statusColor = AppColors.warning;
    } else {
      statusText = 'Payment pending';
      statusColor = AppColors.danger;
    }

    return Card(
      child: ListTile(
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => RoomDetailScreen(roomId: room.id!)));
          _load();
        },
        leading: CircleAvatar(
          backgroundColor: AppColors.background,
          child: Text(
            room.roomNumber,
            style: const TextStyle(
                color: AppColors.gold, fontWeight: FontWeight.w700),
          ),
        ),
        title: Text(room.isOccupied ? room.tenantName : 'Vacant'),
        subtitle: Text(
          statusText,
          style: TextStyle(color: statusColor, fontSize: 12),
        ),
        trailing: room.isOccupied && bill == null
            ? IconButton(
                tooltip: 'Enter reading',
                icon: const Icon(Icons.speed_outlined, color: AppColors.gold),
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ReadingEntryScreen(room: room)));
                  _load();
                },
              )
            : (room.balance > 0
                ? Text(
                    Fmt.money(room.balance),
                    style: const TextStyle(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600),
                  )
                : null),
      ),
    );
  }
}
