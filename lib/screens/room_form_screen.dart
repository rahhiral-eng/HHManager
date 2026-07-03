import 'package:flutter/material.dart';

import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class RoomFormScreen extends StatefulWidget {
  final Room? room;
  const RoomFormScreen({super.key, this.room});

  @override
  State<RoomFormScreen> createState() => _RoomFormScreenState();
}

class _RoomFormScreenState extends State<RoomFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _roomNumber;
  late final TextEditingController _tenantName;
  late final TextEditingController _tenantPhone;
  late final TextEditingController _basicRent;
  late final TextEditingController _rate;
  late final TextEditingController _deposit;
  late final TextEditingController _openingBalance;
  late final TextEditingController _openingReading;
  late final TextEditingController _gasRate;
  late final TextEditingController _gasReading;
  late final TextEditingController _waterRate;
  late final TextEditingController _waterReading;
  late final TextEditingController _parking;
  late final TextEditingController _maintenance;
  late final TextEditingController _notes;

  bool get isEdit => widget.room != null;

  @override
  void initState() {
    super.initState();
    final r = widget.room;
    _roomNumber = TextEditingController(text: r?.roomNumber ?? '');
    _tenantName = TextEditingController(text: r?.tenantName ?? '');
    _tenantPhone = TextEditingController(text: r?.tenantPhone ?? '');
    _basicRent =
        TextEditingController(text: r == null ? '' : r.basicRent.toString());
    _rate =
        TextEditingController(text: r == null ? '' : r.ratePerUnit.toString());
    _deposit = TextEditingController(
        text: r == null ? '' : r.securityDeposit.toString());
    _openingBalance =
        TextEditingController(text: r == null ? '0' : r.balance.toString());
    _openingReading = TextEditingController(
        text: r == null ? '0' : r.lastReading.toString());
    _gasRate =
        TextEditingController(text: r == null ? '' : r.gasRate.toString());
    _gasReading =
        TextEditingController(text: r == null ? '0' : r.gasReading.toString());
    _waterRate =
        TextEditingController(text: r == null ? '' : r.waterRate.toString());
    _waterReading = TextEditingController(
        text: r == null ? '0' : r.waterReading.toString());
    _parking =
        TextEditingController(text: r == null ? '' : r.parking.toString());
    _maintenance = TextEditingController(
        text: r == null ? '' : r.maintenance.toString());
    _notes = TextEditingController(text: r?.notes ?? '');
  }

  @override
  void dispose() {
    for (final c in [
      _roomNumber,
      _tenantName,
      _tenantPhone,
      _basicRent,
      _rate,
      _deposit,
      _openingBalance,
      _openingReading,
      _gasRate,
      _gasReading,
      _waterRate,
      _waterReading,
      _parking,
      _maintenance,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(TextEditingController c) =>
      double.tryParse(c.text.trim()) ?? 0;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final tenant = _tenantName.text.trim();
    final room = Room(
      id: widget.room?.id,
      roomNumber: _roomNumber.text.trim(),
      tenantName: tenant,
      tenantPhone: _tenantPhone.text.trim(),
      basicRent: _num(_basicRent),
      ratePerUnit: _num(_rate),
      securityDeposit: _num(_deposit),
      balance: _num(_openingBalance),
      lastReading: _num(_openingReading),
      gasRate: _num(_gasRate),
      gasReading: _num(_gasReading),
      waterRate: _num(_waterRate),
      waterReading: _num(_waterReading),
      parking: _num(_parking),
      maintenance: _num(_maintenance),
      status: tenant.isEmpty ? RoomStatus.vacant : RoomStatus.occupied,
      notes: _notes.text.trim(),
    );

    if (isEdit) {
      await DBHelper.instance.updateRoom(room);
    } else {
      await DBHelper.instance.insertRoom(room);
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit room' : 'Add room')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field(_roomNumber, 'Room number',
                required: true, keyboard: TextInputType.text),
            _field(_tenantName, 'Tenant name (leave empty if vacant)'),
            _field(_tenantPhone, 'Tenant phone (with or without +91)',
                keyboard: TextInputType.phone),
            _field(_basicRent, 'Basic rent (per month)',
                required: true, keyboard: TextInputType.number),
            _field(_rate, 'Electricity rate (per unit)',
                required: true, keyboard: TextInputType.number),
            const Padding(
              padding: EdgeInsets.only(bottom: 8, top: 4),
              child: Text('Gas (leave rate 0 if not used)',
                  style: TextStyle(
                      color: AppColors.gold, fontWeight: FontWeight.w700)),
            ),
            _field(_gasRate, 'Gas rate (per unit)',
                keyboard: TextInputType.number),
            _field(_gasReading, 'Gas meter reading (opening)',
                keyboard: TextInputType.number),
            const Padding(
              padding: EdgeInsets.only(bottom: 8, top: 4),
              child: Text('Water (leave rate 0 if not used)',
                  style: TextStyle(
                      color: AppColors.gold, fontWeight: FontWeight.w700)),
            ),
            _field(_waterRate, 'Water rate (per unit)',
                keyboard: TextInputType.number),
            _field(_waterReading, 'Water meter reading (opening)',
                keyboard: TextInputType.number),
            const Padding(
              padding: EdgeInsets.only(bottom: 8, top: 4),
              child: Text('Fixed monthly charges',
                  style: TextStyle(
                      color: AppColors.gold, fontWeight: FontWeight.w700)),
            ),
            _field(_parking, 'Parking (per month)',
                keyboard: TextInputType.number),
            _field(_maintenance, 'Maintenance (per month)',
                keyboard: TextInputType.number),
            _field(_deposit, 'Security deposit',
                keyboard: TextInputType.number),
            _field(_openingReading, 'Electricity meter reading (opening)',
                keyboard: TextInputType.number),
            _field(_openingBalance, 'Previous balance (opening, if any)',
                keyboard: TextInputType.number),
            _field(_notes, 'Notes'),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(isEdit ? 'Save changes' : 'Add room'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label, {
    bool required = false,
    TextInputType keyboard = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: c,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label),
        validator: required
            ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
            : null,
      ),
    );
  }
}
