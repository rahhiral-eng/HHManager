import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// Records and lists expenses for the active property, by month.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  DateTime _month = DateTime.now();
  List<Expense> _expenses = const [];
  bool _loading = true;

  String get _monthKey => Fmt.monthKey(_month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await DBHelper.instance.getExpensesForMonth(_monthKey,
        propertyId: AppSettings.instance.activePropertyId);
    if (!mounted) return;
    setState(() {
      _expenses = list;
      _loading = false;
    });
  }

  void _changeMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load();
  }

  Future<void> _addOrEdit({Expense? expense}) async {
    final titleC = TextEditingController(text: expense?.title ?? '');
    final amountC = TextEditingController(
        text: expense == null ? '' : Fmt.reading(expense.amount));
    final notesC = TextEditingController(text: expense?.notes ?? '');
    String category = expense?.category ?? 'General';
    int roomId = expense?.roomId ?? 0;
    const cats = ['General', 'Repair', 'Maintenance', 'Salary', 'Utility', 'Other'];
    final rooms = await DBHelper.instance
        .getRooms(propertyId: AppSettings.instance.activePropertyId);

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          title: Text(expense == null ? 'Add Expense' : 'Edit Expense'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleC,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountC,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in cats)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setInner(() => category = v ?? 'General'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  value: roomId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Unit (Optional - for per-unit analytics)'),
                  items: [
                    const DropdownMenuItem(value: 0, child: Text('Whole property')),
                    for (final r in rooms)
                      DropdownMenuItem(
                          value: r.id,
                          child: Text('Room ${r.roomNumber}'
                              '${r.tenantName.isNotEmpty ? ' - ${r.tenantName}' : ''}')),
                  ],
                  onChanged: (v) => setInner(() => roomId = v ?? 0),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesC,
                  decoration:
                      const InputDecoration(labelText: 'Notes (Optional)'),
                ),
              ],
            ),
          ),
          actions: [
            if (expense != null)
              TextButton(
                onPressed: () async {
                  await DBHelper.instance.deleteExpense(expense.id!);
                  if (context.mounted) Navigator.pop(context, true);
                },
                child: const Text('Delete',
                    style: TextStyle(color: AppColors.danger)),
              ),
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final amount = double.tryParse(amountC.text.trim()) ?? 0;
                if (titleC.text.trim().isEmpty || amount <= 0) return;
                if (expense == null) {
                  await DBHelper.instance.insertExpense(Expense(
                    propertyId: AppSettings.instance.activePropertyId,
                    roomId: roomId,
                    title: titleC.text.trim(),
                    amount: amount,
                    category: category,
                    monthKey: _monthKey,
                    date: DateTime.now().toIso8601String(),
                    notes: notesC.text.trim(),
                  ));
                } else {
                  await DBHelper.instance.updateExpense(Expense(
                    id: expense.id,
                    propertyId: expense.propertyId,
                    roomId: roomId,
                    title: titleC.text.trim(),
                    amount: amount,
                    category: category,
                    monthKey: expense.monthKey,
                    date: expense.date,
                    notes: notesC.text.trim(),
                  ));
                }
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final total = _expenses.fold<double>(0, (s, e) => s + e.amount);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        backgroundColor: AppColors.gold,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.card,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left)),
                Text(Fmt.monthLabel(_monthKey),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                IconButton(
                    onPressed: () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right)),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Total Expenses This Month',
                    style: TextStyle(
                        color: Colors.white70, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(Fmt.money(total),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.gold))
                : _expenses.isEmpty
                    ? Center(
                        child: Text('No Expenses For This Month.',
                            style:
                                TextStyle(color: AppColors.textSecondary)))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: _expenses.length,
                        itemBuilder: (context, i) {
                          final e = _expenses[i];
                          return Card(
                            child: ListTile(
                              title: Text(e.title),
                              subtitle: Text(e.category,
                                  style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12)),
                              trailing: Text(Fmt.money(e.amount),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              onTap: () => _addOrEdit(expense: e),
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
