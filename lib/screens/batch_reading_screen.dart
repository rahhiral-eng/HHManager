import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Enter this month's readings for all rooms on one page and generate all
/// bills in one tap. Rooms whose new reading is lower than the previous one
/// are skipped here (they need the meter-replacement flow on the room page).
class BatchReadingScreen extends StatefulWidget {
  const BatchReadingScreen({super.key});

  @override
  State<BatchReadingScreen> createState() => _BatchReadingScreenState();
}

class _BatchReadingScreenState extends State<BatchReadingScreen> {
  List<Room> _rooms = const [];
  final Map<int, TextEditingController> _controllers = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final monthKey = Fmt.monthKey(DateTime.now());
    final rooms = await DBHelper.instance.getRooms();
    final bills = await DBHelper.instance.getBillsForMonth(monthKey);
    final billed = bills.map((b) => b.roomId).toSet();

    final pending = rooms
        .where((r) => r.isOccupied && !billed.contains(r.id))
        .toList();
    for (final r in pending) {
      _controllers.putIfAbsent(r.id!, () => TextEditingController());
    }
    if (!mounted) return;
    setState(() {
      _rooms = pending;
      _loading = false;
    });
  }

  Future<void> _generateAll() async {
    final entries = <Room, double>{};
    final skippedLower = <String>[];

    for (final room in _rooms) {
      final text = _controllers[room.id]!.text.trim();
      if (text.isEmpty) continue;
      final reading = double.tryParse(text);
      if (reading == null) continue;
      if (reading < room.lastReading) {
        skippedLower.add(room.roomNumber);
        continue;
      }
      entries[room] = reading;
    }

    if (entries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter at least one valid reading.')));
      return;
    }

    double previewTotal = 0;
    for (final e in entries.entries) {
      final units = e.value - e.key.lastReading;
      previewTotal +=
          e.key.basicRent + units * e.key.ratePerUnit + e.key.balance;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Generate ${entries.length} bills?'),
        content: Text(
          'Total to be billed: ${Fmt.money(previewTotal)}.'
          '${skippedLower.isNotEmpty ? '\n\nSkipped (reading lower than previous - use the room page for meter replacement): ${skippedLower.join(', ')}' : ''}'
          '\n\nBills are locked once generated.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Generate all')),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _saving = true);
    for (final e in entries.entries) {
      final room = e.key;
      final units = e.value - room.lastReading;
      await DBHelper.instance.generateBill(
        room: room,
        currentReading: e.value,
        units: units,
        meterNote: '',
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${entries.length} bills generated. '
            'Open the Bills tab to send them.')));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enter all readings')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : _rooms.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'All occupied rooms already have a bill for this month.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: _rooms.length,
                        itemBuilder: (context, i) {
                          final room = _rooms[i];
                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 5),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Room ${room.roomNumber} - ${room.tenantName}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          'Prev: ${Fmt.reading(room.lastReading)}'
                                          '${room.balance > 0 ? '  •  Bal: ${Fmt.money(room.balance)}' : ''}',
                                          style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 120,
                                    child: TextField(
                                      controller: _controllers[room.id],
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.right,
                                      decoration: const InputDecoration(
                                        labelText: 'Reading',
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _saving ? null : _generateAll,
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: Text(_saving
                                ? 'Generating...'
                                : 'Generate all bills'),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
