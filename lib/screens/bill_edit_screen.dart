import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Full editor for an existing (unpaid) bill. Lets the owner correct any
/// charge - rent, fixed charges, all three meter readings, and extra
/// charges - and recomputes the total correctly.
class BillEditScreen extends StatefulWidget {
  final Bill bill;
  const BillEditScreen({super.key, required this.bill});

  @override
  State<BillEditScreen> createState() => _BillEditScreenState();
}

class _BillEditScreenState extends State<BillEditScreen> {
  late final Bill b = widget.bill;

  late final _rent = TextEditingController(text: _n(b.basicRent));
  late final _parking = TextEditingController(text: _n(b.parking));
  late final _maintenance = TextEditingController(text: _n(b.maintenance));
  late final _elecCurr = TextEditingController(text: _n(b.currentReading));
  late final _elecRate = TextEditingController(text: _n(b.ratePerUnit));
  late final _gasCurr = TextEditingController(text: _n(b.gasCurr));
  late final _gasRate = TextEditingController(
      text: _n(b.gasUnits > 0 ? b.gasCharge / b.gasUnits : 0));
  late final _waterCurr = TextEditingController(text: _n(b.waterCurr));
  late final _waterRate = TextEditingController(
      text: _n(b.waterUnits > 0 ? b.waterCharge / b.waterUnits : 0));
  late final _prevBalance = TextEditingController(text: _n(b.previousBalance));

  late List<({String label, TextEditingController amount})> _extras = b
      .extraItems
      .map((e) => (
            label: e.label,
            amount: TextEditingController(text: _n(e.amount)),
          ))
      .toList();

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  double _v(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  bool get _hasGas => b.gasPrev > 0 || b.gasCharge > 0 || _v(_gasRate) > 0;
  bool get _hasWater =>
      b.waterPrev > 0 || b.waterCharge > 0 || _v(_waterRate) > 0;

  double get _liveTotal {
    final units = _v(_elecCurr) - b.previousReading;
    final elec = (units < 0 ? 0 : units) * _v(_elecRate);
    final gUnits = _v(_gasCurr) - b.gasPrev;
    final gas = (gUnits < 0 ? 0 : gUnits) * _v(_gasRate);
    final wUnits = _v(_waterCurr) - b.waterPrev;
    final water = (wUnits < 0 ? 0 : wUnits) * _v(_waterRate);
    final extra = _extras.fold<double>(0, (s, e) => s + _v(e.amount));
    return _v(_rent) +
        elec +
        gas +
        water +
        _v(_parking) +
        _v(_maintenance) +
        extra +
        _v(_prevBalance);
  }

  Future<void> _save() async {
    await DBHelper.instance.updateBillFull(
      original: b,
      basicRent: _v(_rent),
      parking: _v(_parking),
      maintenance: _v(_maintenance),
      currentReading: _v(_elecCurr),
      ratePerUnit: _v(_elecRate),
      gasCurr: _v(_gasCurr),
      gasRate: _v(_gasRate),
      waterCurr: _v(_waterCurr),
      waterRate: _v(_waterRate),
      extraItems: _extras
          .map((e) => (label: e.label, amount: _v(e.amount)))
          .toList(),
      previousBalance: _v(_prevBalance),
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Edit Bill ${b.billNumber}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _header('Rent & Fixed Charges'),
          _field(_rent, 'Basic Rent'),
          _field(_parking, 'Parking'),
          _field(_maintenance, 'Maintenance'),
          _header('Electricity'),
          _readOnly('Previous Reading', _n(b.previousReading)),
          _field(_elecCurr, 'Current Reading'),
          _field(_elecRate, 'Rate Per Unit'),
          if (_hasGas) ...[
            _header('Gas'),
            _readOnly('Previous Reading', _n(b.gasPrev)),
            _field(_gasCurr, 'Current Reading'),
            _field(_gasRate, 'Rate Per Unit'),
          ],
          if (_hasWater) ...[
            _header('Water'),
            _readOnly('Previous Reading', _n(b.waterPrev)),
            _field(_waterCurr, 'Current Reading'),
            _field(_waterRate, 'Rate Per Unit'),
          ],
          _header('Extra Charges'),
          for (int i = 0; i < _extras.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: TextEditingController(text: _extras[i].label)
                        ..selection = TextSelection.collapsed(
                            offset: _extras[i].label.length),
                      decoration:
                          const InputDecoration(labelText: 'Description'),
                      onChanged: (v) => _extras[i] =
                          (label: v, amount: _extras[i].amount),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _extras[i].amount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Amount'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline,
                        color: AppColors.danger),
                    onPressed: () =>
                        setState(() => _extras.removeAt(i)),
                  ),
                ],
              ),
            ),
          TextButton.icon(
            onPressed: () => setState(() => _extras.add(
                (label: 'Extra Charge', amount: TextEditingController()))),
            icon: const Icon(Icons.add),
            label: const Text('Add Extra Charge'),
          ),
          _header('Balance'),
          _field(_prevBalance, 'Previous Balance'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('New Total',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16)),
                Text(Fmt.money(_liveTotal),
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 18)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(text,
            style: const TextStyle(
                color: AppColors.gold,
                fontSize: 15,
                fontWeight: FontWeight.w800)),
      );

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label),
          onChanged: (_) => setState(() {}),
        ),
      );

  Widget _readOnly(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: AppColors.textSecondary)),
            Text(value,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
