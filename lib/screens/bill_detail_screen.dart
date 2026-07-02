import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'payment_screen.dart';

class BillDetailScreen extends StatefulWidget {
  final int billId;
  const BillDetailScreen({super.key, required this.billId});

  @override
  State<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends State<BillDetailScreen> {
  Bill? _bill;
  List<Payment> _payments = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bill = await DBHelper.instance.getBill(widget.billId);
    final payments =
        await DBHelper.instance.getPaymentsForBill(widget.billId);
    if (!mounted) return;
    setState(() {
      _bill = bill;
      _payments = payments;
    });
  }

  /// The bill text shared with the tenant. Per the PRD it never includes
  /// the rate per unit, the amount paid, or the balance after payment.
  String _billText(Bill b) {
    final date = Fmt.date(DateTime.parse(b.billDate));
    final month = Fmt.monthLabel(b.monthKey);
    final buffer = StringBuffer()
      ..writeln('*${Property.name.toUpperCase()}*')
      ..writeln(Property.address)
      ..writeln()
      ..writeln('*RENT BILL - $month*')
      ..writeln('Bill No: ${b.billNumber}')
      ..writeln('Date: $date')
      ..writeln()
      ..writeln('Tenant: ${b.tenantName}')
      ..writeln('Room: ${b.roomNumber}')
      ..writeln()
      ..writeln('Basic Rent: ${Fmt.money(b.basicRent)}')
      ..writeln('Previous Reading: ${Fmt.reading(b.previousReading)}')
      ..writeln('Current Reading: ${Fmt.reading(b.currentReading)}')
      ..writeln('Units Consumed: ${Fmt.reading(b.units)}')
      ..writeln('Electricity Charges: ${Fmt.money(b.electricityCharge)}')
      ..writeln('Previous Balance: ${Fmt.money(b.previousBalance)}')
      ..writeln()
      ..writeln('*TOTAL AMOUNT DUE: ${Fmt.money(b.totalDue)}*')
      ..writeln()
      ..writeln('Thank you,')
      ..writeln(Property.name)
      ..writeln(Property.phone);
    return buffer.toString();
  }

  Future<void> _shareOnWhatsApp(Bill b) async {
    var phone = b.tenantPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.length == 10) phone = '91$phone';

    final text = Uri.encodeComponent(_billText(b));
    final uri = phone.isEmpty
        ? Uri.parse('https://wa.me/?text=$text')
        : Uri.parse('https://wa.me/$phone?text=$text');

    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open WhatsApp.')),
      );
    }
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
      appBar: AppBar(title: Text(bill.billNumber)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // ------- Tenant-facing bill (mirrors the shared text) -------
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Text(
                      Property.name.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.only(top: 4, bottom: 12),
                      child: Text(
                        Property.address,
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
                  _row('Basic rent', Fmt.money(bill.basicRent)),
                  _row('Previous reading', Fmt.reading(bill.previousReading)),
                  _row('Current reading', Fmt.reading(bill.currentReading)),
                  _row('Units consumed', Fmt.reading(bill.units)),
                  _row('Electricity charges',
                      Fmt.money(bill.electricityCharge)),
                  _row('Previous balance', Fmt.money(bill.previousBalance)),
                  const Divider(),
                  _row('TOTAL AMOUNT DUE', Fmt.money(bill.totalDue),
                      bold: true),
                  if (bill.meterNote.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        bill.meterNote,
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _shareOnWhatsApp(bill),
                  icon: const Icon(Icons.share),
                  label: const Text('Share on WhatsApp'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: bill.outstanding <= 0
                      ? null
                      : () async {
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => PaymentScreen(bill: bill)));
                          _load();
                        },
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Record payment'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // ------- Internal records: paid / outstanding / payments -------
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Internal record (not shared with tenant)',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  _row('Status', bill.status.toUpperCase(),
                      valueColor: bill.status == BillStatus.paid
                          ? AppColors.success
                          : (bill.status == BillStatus.partial
                              ? AppColors.warning
                              : AppColors.danger)),
                  _row('Amount paid', Fmt.money(bill.amountPaid)),
                  _row('Outstanding', Fmt.money(bill.outstanding)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text('Payments',
                style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
          ),
          if (_payments.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('No payments recorded for this bill yet.',
                  style: TextStyle(color: AppColors.textSecondary)),
            )
          else
            ..._payments.map(
              (p) => ListTile(
                dense: true,
                leading:
                    const Icon(Icons.check_circle, color: AppColors.success),
                title: Text('${Fmt.money(p.amount)}  •  ${p.mode}'),
                subtitle: Text(
                  '${Fmt.date(DateTime.parse(p.paymentDate))}'
                  '${p.remarks.isNotEmpty ? '  •  ${p.remarks}' : ''}',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              ),
            ),
        ],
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
                  : const TextStyle(color: AppColors.textSecondary)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
