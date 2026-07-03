import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/share_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import '../widgets/format_picker.dart';

class BillDetailScreen extends StatefulWidget {
  final int billId;
  const BillDetailScreen({super.key, required this.billId});

  @override
  State<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends State<BillDetailScreen> {
  Bill? _bill;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bill = await DBHelper.instance.getBill(widget.billId);
    if (!mounted) return;
    setState(() => _bill = bill);
  }

  Future<void> _snack(String msg) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  bool get _isPaid => (_bill?.status == BillStatus.paid);
  bool get _hasPayments => (_bill?.amountPaid ?? 0) > 0;

  Future<void> _editReading() async {
    final bill = _bill!;
    if (_hasPayments) {
      _snack('Payment already recorded - delete payments first to edit.');
      return;
    }
    final controller =
        TextEditingController(text: Fmt.reading(bill.currentReading));

    final newReading = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit current reading'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Previous reading: ${Fmt.reading(bill.previousReading)}',
              style: TextStyle(
                  color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration:
                  const InputDecoration(labelText: 'Current meter reading'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final v = double.tryParse(controller.text.trim());
              Navigator.pop(context, v);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (newReading == null) return;
    if (newReading < bill.previousReading) {
      _snack('Reading cannot be lower than the previous reading.');
      return;
    }
    await DBHelper.instance
        .editBillReading(bill: bill, newCurrentReading: newReading);
    await _load();
    _snack('Bill updated.');
  }

  @override
  Widget build(BuildContext context) {
    final bill = _bill;
    if (bill == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.gold)),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(bill.billNumber),
        actions: [
          if (!_hasPayments)
            IconButton(
              tooltip: 'Edit reading',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _editReading,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Text(
                      AppSettings.instance.businessName.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: EdgeInsets.only(top: 4, bottom: 12),
                      child: Text(
                        AppSettings.instance.address,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ),
                  ),
                  const Divider(),
                  _row('Bill number', bill.billNumber),
                  _row('Bill date', Fmt.date(DateTime.parse(bill.billDate))),
                  _row('Month', Fmt.monthLabel(bill.monthKey)),
                  _row('Tenant', bill.tenantName),
                  _row('Room', bill.roomNumber),
                  const Divider(),
                  _sectionLabel('Rent & Fixed'),
                  _row('Basic rent', Fmt.money(bill.basicRent)),
                  if (bill.parking > 0)
                    _row('Parking', Fmt.money(bill.parking)),
                  if (bill.maintenance > 0)
                    _row('Maintenance', Fmt.money(bill.maintenance)),
                  _sectionLabel('Electricity'),
                  _row('Previous reading', Fmt.reading(bill.previousReading)),
                  _row('Current reading', Fmt.reading(bill.currentReading)),
                  _row('Units consumed', Fmt.reading(bill.units)),
                  _row('Charges', Fmt.money(bill.electricityCharge)),
                  if (bill.gasCharge > 0) ...[
                    _sectionLabel('Gas'),
                    _row('Previous reading', Fmt.reading(bill.gasPrev)),
                    _row('Current reading', Fmt.reading(bill.gasCurr)),
                    _row('Units consumed', Fmt.reading(bill.gasUnits)),
                    _row('Charges', Fmt.money(bill.gasCharge)),
                  ],
                  if (bill.waterCharge > 0) ...[
                    _sectionLabel('Water'),
                    _row('Previous reading', Fmt.reading(bill.waterPrev)),
                    _row('Current reading', Fmt.reading(bill.waterCurr)),
                    _row('Units consumed', Fmt.reading(bill.waterUnits)),
                    _row('Charges', Fmt.money(bill.waterCharge)),
                  ],
                  if (bill.extraItems.isNotEmpty) ...[
                    _sectionLabel('Extra Charges'),
                    for (final e in bill.extraItems)
                      _row(e.label, Fmt.money(e.amount)),
                  ],
                  const SizedBox(height: 6),
                  _row('Previous balance', Fmt.money(bill.previousBalance)),
                  const Divider(),
                  _row('TOTAL AMOUNT DUE', Fmt.money(bill.totalDue),
                      bold: true),
                  if (bill.meterNote.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        bill.meterNote,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Status chip
          Center(
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: (_isPaid ? AppColors.success : AppColors.danger)
                    .withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                bill.status.toUpperCase(),
                style: TextStyle(
                  color: _isPaid ? AppColors.success : AppColors.danger,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              // #4: disabled once payment is complete
              onPressed: _isPaid
                  ? null
                  : () async {
                      final format = await pickBillFormat(context);
                      if (format == null) return;
                      try {
                        await ShareService.sendBill(bill, format);
                        _load();
                      } catch (_) {
                        _snack('Could not share the bill.');
                      }
                    },
              icon: const Icon(Icons.send),
              label: Text(_isPaid
                  ? 'Paid - sharing disabled'
                  : 'Share on WhatsApp'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: AppColors.gold,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _row(String label, String value,
      {bool bold = false, Color? valueColor}) {
    final style = TextStyle(
      color: valueColor ?? (bold ? AppColors.gold : AppColors.textPrimary),
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      fontSize: bold ? 16 : 14,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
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
