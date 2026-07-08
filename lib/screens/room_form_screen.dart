import 'package:flutter/material.dart';

import '../database/db_helper.dart';
import '../services/settings_service.dart';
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
    _emergencyContact =
        TextEditingController(text: r?.emergencyContact ?? '');
    _bloodGroup = TextEditingController(text: r?.bloodGroup ?? '');
    _tenantPaysUtilities = r?.tenantPaysUtilities ?? false;
  }

  late final TextEditingController _emergencyContact;
  late final TextEditingController _bloodGroup;
  bool _tenantPaysUtilities = false;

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
      _emergencyContact,
      _bloodGroup,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(TextEditingController c) =>
      double.tryParse(c.text.trim()) ?? 0;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    // Property this room belongs to: keep existing on edit, else active one.
    final propId =
        widget.room?.propertyId ?? AppSettings.instance.activePropertyId;

    // Duplicate room numbers are blocked only WITHIN the same property.
    final exists = await DBHelper.instance.roomNumberExists(
      _roomNumber.text.trim(),
      excludeId: widget.room?.id,
      propertyId: propId,
    );
    if (exists) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Room "${_roomNumber.text.trim()}" already exists in this property. Use a different number.')));
      return;
    }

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
      propertyId: propId,
      tenantPaysUtilities: _tenantPaysUtilities,
      emergencyContact: _emergencyContact.text.trim(),
      bloodGroup: _bloodGroup.text.trim(),
      // Preserve any pending meter-replacement carry across edits.
      carryUnitsElec: widget.room?.carryUnitsElec ?? 0,
      carryUnitsGas: widget.room?.carryUnitsGas ?? 0,
      carryUnitsWater: widget.room?.carryUnitsWater ?? 0,
      vacantSince: widget.room?.vacantSince ?? '',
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
            _sectionHeader('Tenant & Room Details'),
            _field(_roomNumber, 'Room Number',
                required: true, keyboard: TextInputType.text),
            _field(_tenantName, 'Tenant Name (Leave Empty If Vacant)'),
            _field(_tenantPhone, 'Tenant Phone (With Or Without +91)',
                keyboard: TextInputType.phone),
            _field(_emergencyContact, 'Emergency Contact (Optional)',
                keyboard: TextInputType.phone),
            _field(_bloodGroup, 'Blood Group (Optional)'),
            _field(_deposit, 'Security Deposit',
                keyboard: TextInputType.number),
            _field(_openingBalance, 'Previous Balance (Opening, If Any)',
                keyboard: TextInputType.number),
            _sectionHeader('Rent & Fixed Monthly Charges'),
            _field(_basicRent, 'Basic Rent (Per Month)',
                required: true, keyboard: TextInputType.number),
            _field(_parking, 'Parking (Per Month)',
                keyboard: TextInputType.number),
            _field(_maintenance, 'Maintenance (Per Month)',
                keyboard: TextInputType.number),
            _sectionHeader('Utilities'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tenant Pays Utilities Directly'),
              subtitle: Text(
                'When on, the owner does not charge electricity, gas, or water '
                'on the bill (tenant pays those directly).',
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 12),
              ),
              value: _tenantPaysUtilities,
              activeColor: AppColors.gold,
              onChanged: (v) => setState(() => _tenantPaysUtilities = v),
            ),
            if (!_tenantPaysUtilities) ...[
              _sectionHeader('Electricity'),
              _field(_rate, 'Electricity Rate (Per Unit)',
                  required: true, keyboard: TextInputType.number),
              _field(_openingReading, 'Electricity Meter Reading (Opening)',
                  keyboard: TextInputType.number),
              _sectionHeader('Water (Leave Rate 0 If Not Used)'),
              _field(_waterRate, 'Water Rate (Per Unit)',
                  keyboard: TextInputType.number),
              _field(_waterReading, 'Water Meter Reading (Opening)',
                  keyboard: TextInputType.number),
              _sectionHeader('Gas (Leave Rate 0 If Not Used)'),
              _field(_gasRate, 'Gas Rate (Per Unit)',
                  keyboard: TextInputType.number),
              _field(_gasReading, 'Gas Meter Reading (Opening)',
                  keyboard: TextInputType.number),
            ],
            _sectionHeader('Other'),
            _field(_notes, 'Notes'),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(isEdit ? 'Save Changes' : 'Add Room'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.gold,
          fontSize: 15,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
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
