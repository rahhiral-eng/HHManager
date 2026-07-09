import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/ocr_service.dart';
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

  /// True when this room's tenant pays utilities directly - no meter readings
  /// are collected and no utility charges appear on the bill.
  bool get _tpu => widget.room.tenantPaysUtilities;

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

  Future<void> _generateBill() async {
    // Safety net: never allow a second bill for the same room and month.
    final monthKey = Fmt.monthKey(DateTime.now());
    // Respect a monthly/annual lock.
    final locked = await DBHelper.instance.isMonthEditLocked(
        propertyId: room.propertyId, monthKey: monthKey);
    if (locked) {
      if (!mounted) return;
      _snack('${Fmt.monthLabel(monthKey)} is closed and locked. '
          'Unlock it in Settings > Closing & Lock to make changes.');
      return;
    }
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

    // Tenant pays utilities directly: no meter reading needed. Generate the
    // bill from rent + fixed charges + extras only.
    if (_tpu) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Generate Bill?'),
          content: Text(
            'This tenant pays utilities directly, so the bill covers rent, '
            'fixed charges and any extras only. Total due will be '
            '${Fmt.money(_grandTotal ?? 0)}. Once generated, the bill is '
            'locked and cannot be changed.',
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
        room: widget.room,
        currentReading: widget.room.lastReading,
        units: 0,
        meterNote: '',
        gasCurrent: null,
        waterCurrent: null,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => BillDetailScreen(billId: bill.id!)));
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

  /// Lets the user scan/upload a meter photo, runs OCR, and shows the detected
  /// numbers so they can tap the correct one - which fills [target].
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

    final picker = ImagePicker();
    final XFile? shot;
    try {
      shot = await picker.pickImage(source: source, imageQuality: 90);
    } catch (e) {
      _snack('Could not open the camera/gallery: $e');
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
    if (mounted) Navigator.of(context).pop(); // close spinner
    if (!mounted) return;

    if (numbers.isEmpty) {
      _snack('No numbers detected. Try a clearer, well-lit photo.');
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
              Text('Tap the $label reading',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'These are the numbers found in the photo. Tap the correct '
                'one - you can still edit it after.',
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 12),
              ),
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
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    setState(() {
      target.text = chosen;
    });
  }

  /// A reading TextField with a scan button on the right.
  Widget _readingField(
      TextEditingController c, String label, String scanLabel) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: label),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: 'Scan $scanLabel from photo',
          icon: const Icon(Icons.document_scanner_outlined,
              color: AppColors.gold),
          onPressed: () => _scanInto(c, scanLabel),
        ),
      ],
    );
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
          if (_tpu)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        color: AppColors.gold, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tenant pays utilities directly. No meter readings '
                        'needed - only rent, fixed charges and extras apply.',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (!_tpu)
            _readingField(
                _currentC,
                'Electricity current reading (prev ${Fmt.reading(room.lastReading)})',
                'electricity'),
          if (!_tpu && _mode == 'replaced') ...[
            const SizedBox(height: 12),
            _readingField(_oldFinalC, 'Old meter - final reading',
                'old meter final'),
            const SizedBox(height: 12),
            _readingField(_newStartC, 'New meter - starting reading',
                'new meter start'),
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
          if (!_tpu && _mode == 'reset') ...[
            const SizedBox(height: 12),
            _readingField(_newStartC,
                'Reading at reset (count units from here)', 'reset reading'),
          ],
          if (!_tpu && _mode != 'normal')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: () => setState(() => _mode = 'normal'),
                icon: const Icon(Icons.undo, size: 18),
                label: const Text('Back To Normal Reading'),
              ),
            ),
          if (!_tpu && room.hasGas) ...[
            const SizedBox(height: 12),
            _readingField(
                _gasC,
                'Gas current reading (prev ${Fmt.reading(room.gasReading)})',
                'gas'),
          ],
          if (!_tpu && room.hasWater) ...[
            const SizedBox(height: 12),
            _readingField(
                _waterC,
                'Water current reading (prev ${Fmt.reading(room.waterReading)})',
                'water'),
          ],
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  if (!_tpu)
                    _previewRow('Units consumed',
                        units == null ? '-' : Fmt.reading(units)),
                  if (!_tpu)
                    _previewRow('Electricity charges',
                        electricity == null ? '-' : Fmt.money(electricity)),
                  if (!_tpu && room.hasGas)
                    _previewRow('Gas charges', Fmt.money(gas)),
                  if (!_tpu && room.hasWater)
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
