import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import '../widgets/quick_pay.dart';
import 'properties_screen.dart';
import '../widgets/donut_chart.dart';
import 'reading_entry_screen.dart';
import 'rent_calendar_screen.dart';
import 'room_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, double> _stats = const {};
  Map<String, double> _vacancy = const {};
  List<Room> _rooms = const [];
  Map<int, Bill> _monthBills = const {};
  bool _loading = true;
  bool _noProperty = false;

  String get _monthKey => Fmt.monthKey(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _addFirstProperty() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => const PropertyFormScreen()));
    // Adopt the newly added property as active, then refresh.
    final props = await DBHelper.instance.getProperties();
    if (props.isNotEmpty && AppSettings.instance.activePropertyId == 0) {
      await AppSettings.instance.switchProperty(props.first.id!);
    }
    _load();
  }

  Future<void> _load() async {
    try {
      final noProp = await AppSettings.instance.hasNoProperty();
      if (noProp) {
        if (!mounted) return;
        setState(() {
          _noProperty = true;
          _loading = false;
        });
        return;
      }
      final pid = AppSettings.instance.activePropertyId;
      final stats = await DBHelper.instance.dashboardStats(_monthKey, propertyId: pid);
      final rooms = await DBHelper.instance.getRooms(propertyId: pid);
      final bills = await DBHelper.instance.getBillsForMonth(_monthKey, propertyId: pid);
      final vacancy = await DBHelper.instance.vacancyStats(propertyId: pid);
      final byRoom = <int, Bill>{for (final b in bills) b.roomId: b};
      if (!mounted) return;
      setState(() {
        _noProperty = false;
        _stats = stats;
        _rooms = rooms;
        _monthBills = byRoom;
        _vacancy = vacancy;
        _loading = false;
      });
    } catch (e) {
      // Never leave the dashboard stuck on the spinner if a query fails.
      if (!mounted) return;
      setState(() {
        _loading = false;
        _rooms = const [];
        _stats = const {};
        _monthBills = const {};
        _vacancy = const {};
      });
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load dashboard: $e')));
    }
  }

  ({int paid, int partial, int due, int vacant, int pendingReading}) _counts() {
    int paid = 0, partial = 0, due = 0, vacant = 0, pendingReading = 0;
    for (final room in _rooms) {
      if (!room.isOccupied) {
        vacant++;
        continue;
      }
      final bill = room.id == null ? null : _monthBills[room.id];
      if (bill == null) {
        pendingReading++;
        due++;
      } else if (bill.status == BillStatus.paid) {
        paid++;
      } else if (bill.status == BillStatus.partial) {
        partial++;
      } else {
        due++;
      }
    }
    return (
      paid: paid,
      partial: partial,
      due: due,
      vacant: vacant,
      pendingReading: pendingReading
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: InkWell(
          onTap: _showPropertySwitcher,
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _brandLogo(34),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  AppSettings.instance.businessName,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.arrow_drop_down, color: AppColors.gold),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Rent Collection Calendar',
            icon: const Icon(Icons.calendar_month_outlined,
                color: AppColors.gold),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const RentCalendarScreen())),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : _noProperty
              ? _noPropertyView()
              : RefreshIndicator(
              color: AppColors.gold,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  _collectionHero(),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _quickPayFlow,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Record A Payment'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _pendingExpectedRow(),
                  const SizedBox(height: 12),
                  _vacancyCard(),
                  const SizedBox(height: 18),
                  _roomsOverview(),
                  const SizedBox(height: 18),
                  Text(
                    Fmt.monthLabel(_monthKey),
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (_rooms.isEmpty)
                    Padding(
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
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _brandLogo(double size) {
    if (kIsWeb) {
      // iPhone web app: images live in the database, not in files.
      final data = AppSettings.instance.logoData;
      if (data.isNotEmpty) {
        try {
          return Image.memory(base64Decode(data),
              width: size, height: size, fit: BoxFit.cover);
        } catch (_) {}
      }
      return Image.asset('assets/logo.png', width: size, height: size);
    }
    final path = AppSettings.instance.logoPath;
    if (path != null && File(path).existsSync()) {
      return Image.file(File(path),
          width: size, height: size, fit: BoxFit.cover);
    }
    return Image.asset('assets/logo.png', width: size, height: size);
  }

  Future<void> _showPropertySwitcher() async {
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
              child: Text('Switch Property',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            for (final p in props)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: p.id == activeId
                      ? AppColors.gold
                      : AppColors.background,
                  child: Text(p.prefix,
                      style: TextStyle(
                          color: p.id == activeId
                              ? Colors.white
                              : AppColors.gold,
                          fontWeight: FontWeight.w800,
                          fontSize: 12)),
                ),
                title: Text(p.name),
                trailing: p.id == activeId
                    ? const Icon(Icons.check, color: AppColors.success)
                    : null,
                onTap: () async {
                  Navigator.pop(context);
                  if (p.id != activeId) {
                    await AppSettings.instance.switchProperty(p.id!);
                    _load();
                  }
                },
              ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Manage Properties'),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const PropertiesScreen()));
                _load();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _quickPayFlow() async {
    final rooms = await DBHelper.instance.getRooms(propertyId: AppSettings.instance.activePropertyId);
    final occupied = rooms.where((r) => r.isOccupied).toList();
    if (!mounted) return;
    if (occupied.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No occupied rooms.')));
      return;
    }
    final room = await showModalBottomSheet<Room>(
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
              child: Text('Select A Room',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final r in occupied)
                    ListTile(
                      title: Text('Room ${r.roomNumber}'),
                      subtitle: Text(r.tenantName,
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 12)),
                      trailing: Text(
                        r.balance > 0 ? Fmt.money(r.balance) : 'Clear',
                        style: TextStyle(
                          color: r.balance > 0
                              ? AppColors.warning
                              : AppColors.success,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onTap: () => Navigator.pop(context, r),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (room == null) return;
    final paid = await showQuickPay(context, room);
    if (paid) _load();
  }

  Widget _vacancyCard() {
    final vacant = (_vacancy['vacant'] ?? 0).toInt();
    final total = (_vacancy['total'] ?? 0).toInt();
    final pct = _vacancy['vacancyPct'] ?? 0;
    final lost = _vacancy['lostRent'] ?? 0;
    if (total == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          Icon(
            vacant == 0 ? Icons.check_circle_outline : Icons.meeting_room,
            color: vacant == 0 ? AppColors.success : AppColors.warning,
            size: 34,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vacant == 0
                      ? 'Fully occupied'
                      : '$vacant of $total vacant (${pct.toStringAsFixed(0)}%)',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  vacant == 0
                      ? 'No rent being lost to vacancy.'
                      : 'Estimated rent lost while vacant: ${Fmt.money(lost)}',
                  style: TextStyle(
                      color: vacant == 0
                          ? AppColors.textSecondary
                          : AppColors.danger,
                      fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _noPropertyView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.apartment_outlined,
                size: 72, color: AppColors.gold.withOpacity(0.7)),
            const SizedBox(height: 16),
            const Text(
              'No Property Added',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Add your first property to start managing rooms, bills, and '
              'tenants.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _addFirstProperty,
              icon: const Icon(Icons.add),
              label: const Text('Add Property'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _collectionHero() {
    final collected = _stats['collected'] ?? 0;
    final isLight = AppColors.isLight;
    final gradientColors = isLight
        ? [const Color(0xFFFFF6DD), const Color(0xFFFBEFC9)]
        : [const Color(0xFF20180A), const Color(0xFF141414)];
    final labelColor =
        isLight ? const Color(0xFF8A7A4E) : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold.withOpacity(0.55)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This Month Collection',
                  style: TextStyle(color: labelColor, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  Fmt.money(collected),
                  style: TextStyle(
                    color: isLight
                        ? const Color(0xFF8A6D1B)
                        : AppColors.gold,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppColors.gold,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.trending_up, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _pendingExpectedRow() {
    Widget cell(String label, double value, {Color? color}) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 6),
              FittedBox(
                child: Text(
                  Fmt.money(value),
                  style: TextStyle(
                    color: color ?? AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        cell('Pending Collection', _stats['pending'] ?? 0,
            color: AppColors.warning),
        const SizedBox(width: 10),
        cell('Expected This Month', _stats['expected'] ?? 0),
      ],
    );
  }

  Widget _roomsOverview() {
    final c = _counts();
    Widget legend(Color color, String label, int count) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 13)),
            ),
            Text('$count',
                style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }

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
          Text(
            'Rooms Overview',
            style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              DonutChart(
                size: 130,
                centerTop: '${_rooms.length}',
                centerBottom: 'rooms',
                slices: [
                  DonutSlice(c.paid.toDouble(), AppColors.success, 'Paid'),
                  DonutSlice(
                      c.partial.toDouble(), AppColors.warning, 'Partial'),
                  DonutSlice(c.due.toDouble(), AppColors.danger, 'Due'),
                  DonutSlice(c.vacant.toDouble(), AppColors.textSecondary,
                      'Vacant'),
                ],
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: [
                    legend(AppColors.success, 'Paid', c.paid),
                    legend(AppColors.warning, 'Partial', c.partial),
                    legend(AppColors.danger, 'Due', c.due),
                    legend(AppColors.textSecondary, 'Vacant', c.vacant),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Amount to display on the dashboard room tile. When a bill exists for the
  /// month, show the bill's total (stays visible even after PAID, per request);
  /// otherwise fall back to the room's outstanding balance.
  String _amountLabel(Room room, Bill? bill) {
    if (bill != null) return Fmt.money(bill.totalDue);
    return Fmt.money(room.balance > 0 ? room.balance : 0);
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
                          horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Room ${room.roomNumber}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  room.isOccupied ? room.tenantName : 'Vacant',
                                  style: TextStyle(
                                      color: AppColors.textSecondary,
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
                                _amountLabel(room, bill),
                                style: TextStyle(
                                  color: statusColor == AppColors.textSecondary
                                      ? AppColors.textSecondary
                                      : statusColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          if (room.isOccupied && bill == null)
                            IconButton(
                              tooltip: 'Enter reading',
                              icon: const Icon(Icons.speed_outlined,
                                  color: AppColors.gold),
                              onPressed: () async {
                                await Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            ReadingEntryScreen(room: room)));
                                _load();
                              },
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
