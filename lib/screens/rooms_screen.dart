import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../services/settings_service.dart';
import '../widgets/property_switcher.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/quick_pay.dart';
import 'room_detail_screen.dart';
import 'room_form_screen.dart';

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  List<Room> _rooms = const [];
  Map<int, Bill> _monthBills = const {};
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rooms = await DBHelper.instance.getRooms(propertyId: AppSettings.instance.activePropertyId);
    final bills =
        await DBHelper.instance.getBillsForMonth(Fmt.monthKey(DateTime.now()), propertyId: AppSettings.instance.activePropertyId);
    if (!mounted) return;
    setState(() {
      _rooms = rooms;
      _monthBills = {for (final b in bills) b.roomId: b};
      _loading = false;
    });
  }

  List<Room> get _filtered {
    if (_query.trim().isEmpty) return _rooms;
    final q = _query.toLowerCase();
    return _rooms
        .where((r) =>
            r.roomNumber.toLowerCase().contains(q) ||
            r.tenantName.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: PropertySwitcherTitle(fallbackTitle: 'Rooms', onChanged: _load)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RoomFormScreen()));
          _load();
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Room'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search room or tenant',
                      hintStyle: TextStyle(color: AppColors.textSecondary),
                      prefixIcon: Icon(Icons.search,
                          color: AppColors.textSecondary),
                    ),
                  ),
                ),
                Expanded(
                  child: _filtered.isEmpty
                      ? Center(
                          child: Text(
                            _rooms.isEmpty
                                ? 'No rooms yet.\nTap "Add room" to create the first one.'
                                : 'No rooms match your search.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(
                              top: 4, bottom: 92, left: 14, right: 14),
                          itemCount: _filtered.length,
                          itemBuilder: (context, i) =>
                              _roomTile(_filtered[i]),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _roomTile(Room room) {
    final bill = room.id == null ? null : _monthBills[room.id];

    String statusText;
    Color statusColor;
    if (!room.isOccupied) {
      statusText = 'VACANT';
      statusColor = AppColors.textSecondary;
    } else if (bill == null) {
      statusText = 'READING';
      statusColor = AppColors.warning;
    } else if (bill.status == BillStatus.paid) {
      statusText = 'PAID';
      statusColor = AppColors.success;
    } else if (bill.status == BillStatus.partial) {
      statusText = 'PARTIAL';
      statusColor = AppColors.warning;
    } else {
      statusText = 'DUE';
      statusColor = AppColors.danger;
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => RoomDetailScreen(roomId: room.id!)));
              _load();
            },
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Container(width: 4, color: statusColor),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 13),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Room ${room.roomNumber}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15)),
                                const SizedBox(height: 3),
                                Text(
                                  room.isOccupied
                                      ? room.tenantName
                                      : (DBHelper.vacantDays(room) > 0
                                          ? 'Vacant ${DBHelper.vacantDays(room)} days'
                                          : 'Vacant'),
                                  style: TextStyle(
                                      color: room.isOccupied
                                          ? AppColors.textSecondary
                                          : AppColors.warning,
                                      fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  statusText,
                                  style: TextStyle(
                                      color: statusColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                bill != null
                                    ? Fmt.money(bill.totalDue)
                                    : Fmt.money(
                                        room.balance > 0 ? room.balance : 0),
                                style: TextStyle(
                                  color:
                                      statusColor == AppColors.textSecondary
                                          ? AppColors.textSecondary
                                          : statusColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          if (room.isOccupied)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: IconButton(
                                tooltip: 'Record Payment',
                                icon: const Icon(Icons.payments_outlined,
                                    color: AppColors.success),
                                onPressed: () async {
                                  final paid =
                                      await showQuickPay(context, room);
                                  if (paid) _load();
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
