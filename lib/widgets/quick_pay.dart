import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Shows a compact "record payment" dialog for a room's current outstanding
/// bill, so payment can be logged in one step from anywhere (room cards,
/// dashboard, bills list). Returns true if a payment was recorded.
Future<bool> showQuickPay(BuildContext context, Room room) async {
  // Find the most recent unpaid/partial bill for this room.
  final bills = await DBHelper.instance.getBillsForRoom(room.id!);
  Bill? target;
  for (final b in bills) {
    if (b.status != BillStatus.paid) {
      target = b;
      break;
    }
  }

  if (!context.mounted) return false;

  if (target == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('No pending bill for Room ${room.roomNumber}.')));
    return false;
  }

  final bill = target;
  final amountC =
      TextEditingController(text: bill.outstanding.toStringAsFixed(0));
  String mode = 'Cash';

  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setInner) => AlertDialog(
        title: Text('Payment - Room ${room.roomNumber}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${bill.tenantName}  •  ${Fmt.monthLabel(bill.monthKey)}\n'
              'Outstanding: ${Fmt.money(bill.outstanding)}',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: amountC,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration:
                  const InputDecoration(labelText: 'Amount Received'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: mode,
              decoration: const InputDecoration(labelText: 'Mode'),
              items: const [
                DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                DropdownMenuItem(value: 'Bank', child: Text('Bank')),
              ],
              onChanged: (v) => setInner(() => mode = v ?? 'Cash'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save Payment')),
        ],
      ),
    ),
  );

  if (ok != true) return false;
  final amount = double.tryParse(amountC.text.trim());
  if (amount == null || amount <= 0) return false;

  await DBHelper.instance.recordPayment(Payment(
    billId: bill.id!,
    roomId: room.id!,
    amount: amount,
    mode: mode,
    paymentDate: DateTime.now().toIso8601String(),
    remarks: '',
  ));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Payment of ${Fmt.money(amount)} recorded.')));
  }
  return true;
}
