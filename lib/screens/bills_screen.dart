import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../services/settings_service.dart';
import '../widgets/property_switcher.dart';
import '../models/models.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../widgets/format_picker.dart';
import 'batch_reading_screen.dart';
import 'bill_detail_screen.dart';

class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key});

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  DateTime _month = DateTime.now();
  List<Bill> _bills = const [];
  bool _loading = true;

  String get _monthKey => Fmt.monthKey(_month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final bills = await DBHelper.instance.getBillsForMonth(_monthKey, propertyId: AppSettings.instance.activePropertyId);
    if (!mounted) return;
    setState(() {
      _bills = bills;
      _loading = false;
    });
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load();
  }

  /// Sends bills one after another: asks the format once, then shows a
  /// stepper sheet where each tap sends the next tenant's bill.
  /// (WhatsApp does not allow fully automatic bulk sending, so this is one
  /// tap per tenant.)
  Future<void> _sendAll() async {
    if (_bills.isEmpty) return;

    final format = await pickBillFormat(context);
    if (format == null) return;

    int index = 0;

    await showModalBottomSheet(
      context: context,
      isDismissible: true,
      backgroundColor: AppColors.card,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          if (index >= _bills.length) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle,
                        color: AppColors.success, size: 56),
                    const SizedBox(height: 16),
                    const Text(
                      'All bills sent!',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_bills.length} bill${_bills.length == 1 ? '' : 's'} processed for '
                      '${Fmt.monthLabel(_monthKey)}.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Done'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          final bill = _bills[index];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Sending ${index + 1} of ${_bills.length}  '
                    '(${format == BillFormat.pdf ? "PDF" : format == BillFormat.image ? "Image" : "Text"})',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Room ${bill.roomNumber} - ${bill.tenantName}',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    Fmt.money(bill.totalDue),
                    style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 15,
                        fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () =>
                              setSheetState(() => index++),
                          child: const Text('Skip'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await ShareService.sendBill(bill, format);
                            setSheetState(() => index++);
                          },
                          icon: const Icon(Icons.send),
                          label: const Text('Send On WhatsApp'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: PropertySwitcherTitle(fallbackTitle: 'Bills', onChanged: _load)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final changed = await Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => const BatchReadingScreen()));
          if (changed == true) _load();
        },
        icon: const Icon(Icons.speed_outlined),
        label: const Text('Enter All Readings'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                        onPressed: () => _shiftMonth(-1),
                        icon: const Icon(Icons.chevron_left,
                            color: AppColors.gold)),
                    Text(
                      Fmt.monthLabel(_monthKey),
                      style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 17,
                          fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                        onPressed: () => _shiftMonth(1),
                        icon: const Icon(Icons.chevron_right,
                            color: AppColors.gold)),
                  ],
                ),
                if (_bills.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _sendAll,
                        icon: const Icon(Icons.send),
                        label: Text(
                            'Send all ${_bills.length} bills on WhatsApp'),
                      ),
                    ),
                  ),
                Expanded(
                  child: _bills.isEmpty
                      ? Center(
                          child: Text(
                            'No bills for this month yet.\nTap "Enter all readings" to generate them.',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(
                              top: 8, bottom: 92, left: 14, right: 14),
                          itemCount: _bills.length,
                          itemBuilder: (context, i) {
                            final bill = _bills[i];
                            Color color;
                            switch (bill.status) {
                              case BillStatus.paid:
                                color = AppColors.success;
                                break;
                              case BillStatus.partial:
                                color = AppColors.warning;
                                break;
                              default:
                                color = AppColors.danger;
                            }
                            return Card(
                              margin:
                                  const EdgeInsets.symmetric(vertical: 5),
                              child: ListTile(
                                onTap: () async {
                                  await Navigator.of(context).push(
                                      MaterialPageRoute(
                                          builder: (_) => BillDetailScreen(
                                              billId: bill.id!)));
                                  _load();
                                },
                                title: Text(
                                    'Room ${bill.roomNumber} - ${bill.tenantName}'),
                                subtitle: Text(
                                  '${bill.billNumber}  •  ${Fmt.money(bill.totalDue)}',
                                  style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: color.withOpacity(0.15),
                                        borderRadius:
                                            BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        bill.status.toUpperCase(),
                                        style: TextStyle(
                                            color: color,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: bill.status == BillStatus.paid
                                          ? 'Paid - sharing disabled'
                                          : 'Send on WhatsApp',
                                      icon: Icon(Icons.send,
                                          color: bill.status ==
                                                  BillStatus.paid
                                              ? AppColors.textSecondary
                                              : AppColors.gold,
                                          size: 20),
                                      onPressed: bill.status ==
                                              BillStatus.paid
                                          ? null
                                          : () async {
                                              final format =
                                                  await pickBillFormat(
                                                      context);
                                              if (format == null) return;
                                              await ShareService.sendBill(
                                                  bill, format);
                                              _load();
                                            },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
