import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Add/view one-off charges (damage, repair, etc.) for a room. Unbilled
/// entries are pulled into the next generated bill.
class ExtraChargesScreen extends StatefulWidget {
  final Room room;
  const ExtraChargesScreen({super.key, required this.room});

  @override
  State<ExtraChargesScreen> createState() => _ExtraChargesScreenState();
}

class _ExtraChargesScreenState extends State<ExtraChargesScreen> {
  List<ExtraCharge> _charges = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await DBHelper.instance.getExtraCharges(widget.room.id!);
    if (!mounted) return;
    setState(() {
      _charges = list;
      _loading = false;
    });
  }

  Future<void> _add() async {
    final amountC = TextEditingController();
    final descC = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Extra Charge'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descC,
              decoration: const InputDecoration(
                  labelText: 'Description (e.g. broken window repair)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add')),
        ],
      ),
    );

    if (ok != true) return;
    final amount = double.tryParse(amountC.text.trim());
    if (amount == null || amount == 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid amount.')));
      return;
    }
    final now = DateTime.now();
    await DBHelper.instance.addExtraCharge(ExtraCharge(
      roomId: widget.room.id!,
      amount: amount,
      description: descC.text.trim(),
      createdDate: now.toIso8601String(),
      monthKey: Fmt.monthKey(now),
    ));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Extra Charges - Room ${widget.room.roomNumber}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Add Charge'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : _charges.isEmpty
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No extra charges yet.\nTap "Add charge" to record damage, repairs, etc.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _charges.length,
                  itemBuilder: (context, i) {
                    final c = _charges[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      child: ListTile(
                        title: Text(
                          c.description.isEmpty ? 'Charge' : c.description,
                        ),
                        subtitle: Text(
                          '${Fmt.monthLabel(c.monthKey)}'
                          '${c.billed ? "  •  Billed" : "  •  Pending"}',
                          style: TextStyle(
                            color: c.billed
                                ? AppColors.success
                                : AppColors.warning,
                            fontSize: 12,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              Fmt.money(c.amount),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700),
                            ),
                            if (!c.billed)
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    color: AppColors.danger, size: 20),
                                onPressed: () async {
                                  await DBHelper.instance
                                      .deleteExtraCharge(c.id!);
                                  _load();
                                },
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
