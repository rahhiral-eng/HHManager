import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class PaymentScreen extends StatefulWidget {
  final Bill bill;
  const PaymentScreen({super.key, required this.bill});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _amountC = TextEditingController();
  final _remarksC = TextEditingController();
  String _mode = 'Cash';
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountC.text = Fmt.reading(widget.bill.outstanding);
  }

  @override
  void dispose() {
    _amountC.dispose();
    _remarksC.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountC.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount.')),
      );
      return;
    }

    setState(() => _saving = true);
    // Respect a monthly/annual lock on the bill's month.
    final locked = await DBHelper.instance.isMonthEditLocked(
        propertyId: widget.bill.propertyId, monthKey: widget.bill.monthKey);
    if (locked) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${Fmt.monthLabel(widget.bill.monthKey)} is closed '
              'and locked. Unlock it in Settings > Closing & Lock first.')));
      return;
    }
    await DBHelper.instance.recordPayment(Payment(
      billId: widget.bill.id!,
      roomId: widget.bill.roomId,
      amount: amount,
      mode: _mode,
      paymentDate: _date.toIso8601String(),
      remarks: _remarksC.text.trim(),
    ));
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.bill;
    return Scaffold(
      appBar: AppBar(title: const Text('Record Payment')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text(
                  '${bill.tenantName}  •  Room ${bill.roomNumber}'),
              subtitle: Text(
                '${bill.billNumber}  •  Outstanding ${Fmt.money(bill.outstanding)}',
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountC,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Amount received'),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _mode,
            decoration: const InputDecoration(labelText: 'Payment mode'),
            dropdownColor: AppColors.card,
            items: const [
              DropdownMenuItem(value: 'Cash', child: Text('Cash')),
              DropdownMenuItem(value: 'UPI', child: Text('UPI')),
              DropdownMenuItem(value: 'Bank', child: Text('Bank')),
            ],
            onChanged: (v) => setState(() => _mode = v ?? 'Cash'),
          ),
          const SizedBox(height: 14),
          ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: AppColors.cardBorder),
            ),
            tileColor: AppColors.card,
            leading: const Icon(Icons.event),
            title: Text('Payment date: ${Fmt.date(_date)}'),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (picked != null) setState(() => _date = picked);
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _remarksC,
            decoration: const InputDecoration(labelText: 'Remarks (optional)'),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_saving ? 'Saving...' : 'Save payment'),
          ),
        ],
      ),
    );
  }
}
