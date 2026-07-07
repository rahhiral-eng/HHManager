import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'bill_detail_screen.dart';

/// PRD sections 9-11: enter only the current reading; the app knows the
/// previous reading. Handles meter replacement / reset / wrong entry when
/// the new reading is lower than the previous one.
class ReadingEntryScreen extends StatefulWidget {
  final Room room;
  const ReadingEntryScreen({super.key, required this.room});

  @override
  State<ReadingEntryScreen> createState() => _ReadingEntryScreenState();
}

class _ReadingEntryScreenState extends State<ReadingEntryScreen> {
  final _currentC = TextEditingController();
  final _gasC = TextEditingController();
  final _waterC = TextEditingController();
  final _oldFinalC = TextEditingController();
  final _newStartC = TextEditingController(text: '0');

  // 'normal' | 'replaced' | 'reset'
  String _mode = 'normal';
  bool _saving = false;
  List<ExtraCharge> _extras = const [];

  Room get room => widget.room;

  @override
  void initState() {
    super.initState();
    _loadExtras();
  }

  Future<void> _loadExtras() async {
    final list =
        await DBHelper.instance.getUnbilledExtraCharges(room.id!);
    if (!mounted) return;
    setState(() => _extras = list);
  }

  double get _extraTotal => _extras.fold<double>(0, (s, e) => s + e.amount);

  /// Single source of truth for the bill total shown in preview, in the
  /// confirm dialog, and (matching) computed in generateBill.
  double? get _grandTotal {
    final units = _units;
    if (units == null) return null;
    return room.basicRent +
        units * room.ratePerUnit +
        _gasCharge +
        _waterCharge +
        room.parking +
        room.maintenance +
        _extraTotal +
        room.balance;
  }

  double? get _current => double.tryParse(_currentC.text.trim());

  double? get _units {
    final current = _current;
    if (current == null) return null;

    switch (_mode) {
      case 'replaced':
        final oldFinal = double.tryParse(_oldFinalC.text.trim());
        final newStart = double.tryParse(_newStartC.text.trim());
        if (oldFinal == null || newStart == null) return null;
        final u = (oldFinal - room.lastReading) + (current - newStart);
        return u < 0 ? null : u;
      case 'reset':
        final newStart = double.tryParse(_newStartC.text.trim());
        if (newStart == null) return null;
        final u = current - newStart;
        return u < 0 ? null : u;
      default:
        final u = current - room.lastReading;
        return u < 0 ? null : u;
    }
  }

  String get _meterNote {
    switch (_mode) {
      case 'replaced':
        return 'Meter replaced. Old meter final: ${_oldFinalC.text.trim()}, '
            'new meter start: ${_newStartC.text.trim()}.';
      case 'reset':
        return 'Meter reset. Counting from: ${_newStartC.text.trim()}.';
      default:
        return '';
    }
  }

  @override
  void dispose() {
    _currentC.dispose();
    _gasC.dispose();
    _waterC.dispose();
    _oldFinalC.dispose();
    _newStartC.dispose();
    super.dispose();
  }

  double? get _gasCurrent =>
      room.hasGas ? double.tryParse(_gasC.text.trim()) : null;
  double? get _waterCurrent =>
      room.hasWater ? double.tryParse(_waterC.text.trim()) : null;

  double get _gasCharge {
    final c = _gasCurrent;
    if (!room.hasGas || c == null) return 0;
    final u = c - room.gasReading;
    return u < 0 ? 0 : u * room.gasRate;
  }

  double get _waterCharge {
    final c = _waterCurrent;
    if (!room.hasWater || c == null) return 0;
    final u = c - room.waterReading;
    return u < 0 ? 0 : u * room.waterRate;
  }

  Future<void> _askLowerReadingReason() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Reading Is Lower Than Previous'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'replaced'),
            child: const ListTile(
                leading: Icon(Icons.swap_horiz), title: Text('Meter Replaced')),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'reset'),
            child: const ListTile(
                leading: Icon(Icons.restart_alt), title: Text('Meter Reset')),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'wrong'),
            child: const ListTile(
                leading: Icon(Icons.backspace_outlined),
                title: Text('Wrong Entry - Re-Enter')),
          ),
        ],
      ),
    );

    if (choice == 'replaced' || choice == 'reset') {
      setState(() => _mode = choice!);
    } else {
      setState(() {
        _mode = 'normal';
        _currentC.clear();
      });
    }
  }

  /// Proactively declare a meter replacement or reset (independent of whether
  /// the new reading is lower).
  Future<void> _askMeterChange() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Meter Replaced Or Reset?'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'replaced'),
            child: const ListTile(
                leading: Icon(Icons.swap_horiz),
                title: Text('Meter Replaced'),
                subtitle: Text('Old meter swapped for a new one')),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'reset'),
            child: const ListTile(
                leading: Icon(Icons.restart_alt),
                title: Text('Meter Reset'),
                subtitle: Text('Same meter, rolled back to a value')),
          ),
        ],
      ),
    );
    if (choice == 'replaced' || choice == 'reset') {
      setState(() => _mode = choice!);
    }
  }

  Future<void> _generateBill() async {
    // Safety net: never allow a second bill for the same room and month.
    final monthKey = Fmt.monthKey(DateTime.now());
    final existing =
        await DBHelper.instance.getBillForRoomMonth(room.id!, monthKey);
    if (existing != null) {
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Bill Already Generated'),
          content: Text(
            'A bill for ${Fmt.monthLabel(monthKey)} already exists for '
            'Room ${room.roomNumber} (${existing.billNumber}).',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK')),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final current = _current;
    final units = _units;
    if (current == null) {
      _snack('Enter the current meter reading.');
      return;
    }
    if (_mode == 'normal' && current < room.lastReading) {
      await _askLowerReadingReason();
      return;
    }
    if (units == null) {
      _snack('Check the meter figures - units could not be calculated.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Generate Bill?'),
        content: Text(
          'Total due will be ${Fmt.money(_grandTotal ?? 0)}'
          '${_extraTotal > 0 ? ' (includes ${Fmt.money(_extraTotal)} extra charges)' : ''}. '
          'Once generated, the bill is locked and cannot be changed.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Generate Bill')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _saving = true);
    final bill = await DBHelper.instance.generateBill(
      room: room,
      currentReading: current,
      units: units,
      meterNote: _meterNote,
      gasCurrent: _gasCurrent,
      waterCurrent: _waterCurrent,
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => BillDetailScreen(billId: bill.id!)));
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final units = _units;
    final electricity = units == null ? null : units * room.ratePerUnit;
    final gas = _gasCharge;
    final water = _waterCharge;
    final total = _grandTotal;

    return Scaffold(
      appBar: AppBar(title: Text('Reading - Room ${room.roomNumber}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tenant: ${room.tenantName}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (room.balance > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Previous balance: ${Fmt.money(room.balance)}',
                      style: const TextStyle(color: AppColors.warning),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _currentC,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                labelText:
                    'Electricity current reading (prev ${Fmt.reading(room.lastReading)})'),
            onChanged: (_) => setState(() {}),
          ),
          if (_mode == 'normal')
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _askMeterChange,
                icon: const Icon(Icons.build_outlined, size: 18),
                label: const Text('Meter Replaced / Reset?'),
              ),
            ),
          if (_mode == 'replaced') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _oldFinalC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Old meter - final reading'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newStartC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'New meter - starting reading'),
              onChanged: (_) => setState(() {}),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Units = (old final - previous) + (current - new start). '
                'Next month continues from the new meter automatically.',
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 11),
              ),
            ),
          ],
          if (_mode == 'reset') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _newStartC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Reading at reset (count units from here)'),
              onChanged: (_) => setState(() {}),
            ),
          ],
          if (_mode != 'normal')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: () => setState(() => _mode = 'normal'),
                icon: const Icon(Icons.undo, size: 18),
                label: const Text('Back To Normal Reading'),
              ),
            ),
          if (room.hasGas) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _gasC,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText:
                      'Gas current reading (prev ${Fmt.reading(room.gasReading)})'),
              onChanged: (_) => setState(() {}),
            ),
          ],
          if (room.hasWater) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _waterC,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText:
                      'Water current reading (prev ${Fmt.reading(room.waterReading)})'),
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _previewRow('Units consumed',
                      units == null ? '-' : Fmt.reading(units)),
                  _previewRow('Electricity charges',
                      electricity == null ? '-' : Fmt.money(electricity)),
                  if (room.hasGas)
                    _previewRow('Gas charges', Fmt.money(gas)),
                  if (room.hasWater)
                    _previewRow('Water charges', Fmt.money(water)),
                  _previewRow('Basic rent', Fmt.money(room.basicRent)),
                  if (room.parking > 0)
                    _previewRow('Parking', Fmt.money(room.parking)),
                  if (room.maintenance > 0)
                    _previewRow('Maintenance', Fmt.money(room.maintenance)),
                  _previewRow('Previous balance', Fmt.money(room.balance)),
                  for (final e in _extras)
                    _previewRow(
                      e.description.isEmpty ? 'Extra charge' : e.description,
                      Fmt.money(e.amount),
                    ),
                  const Divider(),
                  _previewRow(
                    'TOTAL DUE',
                    total == null ? '-' : Fmt.money(total),
                    bold: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _saving ? null : _generateBill,
            icon: const Icon(Icons.receipt_long_outlined),
            label: Text(_saving ? 'Generating...' : 'Generate bill'),
          ),
        ],
      ),
    );
  }

  Widget _previewRow(String label, String value, {bool bold = false}) {
    final style = TextStyle(
      color: bold ? AppColors.gold : AppColors.textPrimary,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      fontSize: bold ? 16 : 14,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: bold
                  ? style
                  : TextStyle(color: AppColors.textSecondary)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
