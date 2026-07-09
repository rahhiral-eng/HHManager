import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../services/ocr_service.dart';
import '../services/settings_service.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Enter this month's readings for all rooms on one page and generate all
/// bills in one tap. Rooms with gas/water metering get extra reading fields.
/// Rooms whose new electricity reading is lower than the previous one are
/// skipped here (they need the meter-replacement flow on the room page).
class BatchReadingScreen extends StatefulWidget {
  const BatchReadingScreen({super.key});

  @override
  State<BatchReadingScreen> createState() => _BatchReadingScreenState();
}

class _BatchReadingScreenState extends State<BatchReadingScreen> {
  List<Room> _rooms = const [];
  final Map<int, TextEditingController> _elec = {};
  final Map<int, TextEditingController> _gas = {};
  final Map<int, TextEditingController> _water = {};
  final Map<int, double> _extraTotals = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [..._elec.values, ..._gas.values, ..._water.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final monthKey = Fmt.monthKey(DateTime.now());
    final rooms = await DBHelper.instance.getRooms(propertyId: AppSettings.instance.activePropertyId);
    final bills = await DBHelper.instance.getBillsForMonth(monthKey, propertyId: AppSettings.instance.activePropertyId);
    final billed = bills.map((b) => b.roomId).toSet();

    final pending =
        rooms.where((r) => r.isOccupied && !billed.contains(r.id)).toList();
    for (final r in pending) {
      _elec.putIfAbsent(r.id!, () => TextEditingController());
      if (r.hasGas) _gas.putIfAbsent(r.id!, () => TextEditingController());
      if (r.hasWater) _water.putIfAbsent(r.id!, () => TextEditingController());
      final extras = await DBHelper.instance.getUnbilledExtraCharges(r.id!);
      _extraTotals[r.id!] =
          extras.fold<double>(0, (s, e) => s + e.amount);
    }
    if (!mounted) return;
    setState(() {
      _rooms = pending;
      _loading = false;
    });
  }

  Future<void> _generateAll() async {
    // Collect valid entries.
    final valid = <Room>[];
    final elecReading = <int, double>{};
    final gasReading = <int, double>{};
    final waterReading = <int, double>{};
    final skippedLower = <String>[];

    for (final room in _rooms) {
      final text = _elec[room.id]!.text.trim();
      if (text.isEmpty) continue;
      final reading = double.tryParse(text);
      if (reading == null) continue;
      if (reading < room.lastReading) {
        skippedLower.add(room.roomNumber);
        continue;
      }
      elecReading[room.id!] = reading;
      if (room.hasGas) {
        final g = double.tryParse(_gas[room.id]!.text.trim());
        if (g != null && g >= room.gasReading) gasReading[room.id!] = g;
      }
      if (room.hasWater) {
        final w = double.tryParse(_water[room.id]!.text.trim());
        if (w != null && w >= room.waterReading) waterReading[room.id!] = w;
      }
      valid.add(room);
    }

    if (valid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter at least one valid electricity reading.')));
      return;
    }

    // Preview total that matches generateBill exactly.
    double previewTotal = 0;
    for (final room in valid) {
      final units = elecReading[room.id]! - room.lastReading;
      double gasCharge = 0;
      if (gasReading.containsKey(room.id)) {
        gasCharge = (gasReading[room.id]! - room.gasReading) * room.gasRate;
      }
      double waterCharge = 0;
      if (waterReading.containsKey(room.id)) {
        waterCharge =
            (waterReading[room.id]! - room.waterReading) * room.waterRate;
      }
      previewTotal += room.basicRent +
          units * room.ratePerUnit +
          gasCharge +
          waterCharge +
          room.parking +
          room.maintenance +
          (_extraTotals[room.id] ?? 0) +
          room.balance;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Generate ${valid.length} bills?'),
        content: Text(
          'Total to be billed: ${Fmt.money(previewTotal)}.'
          '${skippedLower.isNotEmpty ? '\n\nSkipped (electricity reading lower than previous - use the room page for meter replacement): ${skippedLower.join(', ')}' : ''}'
          '\n\nBills are locked once generated.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Generate All')),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _saving = true);
    for (final room in valid) {
      final units = elecReading[room.id]! - room.lastReading;
      await DBHelper.instance.generateBill(
        room: room,
        currentReading: elecReading[room.id]!,
        units: units,
        meterNote: '',
        gasCurrent: gasReading[room.id],
        waterCurrent: waterReading[room.id],
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${valid.length} bills generated. '
            'Open the Bills tab to send them.')));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enter All Readings')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : _rooms.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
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
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Room ${room.roomNumber} - ${room.tenantName}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Elec prev: ${Fmt.reading(room.lastReading)}'
                                    '${room.balance > 0 ? '  •  Bal: ${Fmt.money(room.balance)}' : ''}'
                                    '${(_extraTotals[room.id] ?? 0) > 0 ? '  •  Extra: ${Fmt.money(_extraTotals[room.id]!)}' : ''}',
                                    style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12),
                                  ),
                                  const SizedBox(height: 10),
                                  _readingField(
                                      'Electricity reading', _elec[room.id]!),
                                  if (room.hasGas) ...[
                                    const SizedBox(height: 8),
                                    _readingField(
                                        'Gas reading (prev ${Fmt.reading(room.gasReading)})',
                                        _gas[room.id]!),
                                  ],
                                  if (room.hasWater) ...[
                                    const SizedBox(height: 8),
                                    _readingField(
                                        'Water reading (prev ${Fmt.reading(room.waterReading)})',
                                        _water[room.id]!),
                                  ],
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

  Widget _readingField(String label, TextEditingController c) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: label,
              isDense: true,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Scan from photo',
          icon: const Icon(Icons.document_scanner_outlined,
              color: AppColors.gold),
          onPressed: () => _scanInto(c, label),
        ),
      ],
    );
  }

  Future<void> _scanInto(TextEditingController target, String label) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final XFile? shot;
    try {
      shot = await ImagePicker().pickImage(source: source, imageQuality: 90);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not open: $e')));
      }
      return;
    }
    if (shot == null) return;
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
            child: CircularProgressIndicator(color: AppColors.gold)),
      );
    }
    final numbers = await OcrService.readNumbers(shot.path);
    if (mounted) Navigator.of(context).pop();
    if (!mounted) return;
    if (numbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No numbers detected. Try a clearer photo.')));
      return;
    }
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tap the correct reading',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in numbers)
                    ActionChip(
                      label: Text(n,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                      onPressed: () => Navigator.pop(context, n),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    setState(() => target.text = chosen);
  }
}
