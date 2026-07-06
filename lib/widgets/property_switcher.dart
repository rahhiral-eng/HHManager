import 'package:flutter/material.dart';

import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// A compact property switcher usable as an AppBar title on any screen.
/// Tapping it opens a bottom sheet to switch the active property. When
/// [includeAllOption] is true, an "All Properties" choice is offered and
/// reported via [onAllSelected] (propertyId == null).
class PropertySwitcherTitle extends StatelessWidget {
  final String fallbackTitle;
  final bool includeAllOption;
  final bool allSelected;
  final VoidCallback onChanged;
  final ValueChanged<bool>? onAllSelected;

  const PropertySwitcherTitle({
    super.key,
    required this.fallbackTitle,
    required this.onChanged,
    this.includeAllOption = false,
    this.allSelected = false,
    this.onAllSelected,
  });

  Future<void> _open(BuildContext context) async {
    final props = await DBHelper.instance.getProperties();
    final activeId = AppSettings.instance.activePropertyId;
    if (!context.mounted) return;
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Select Property',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            if (includeAllOption)
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.gold,
                  child: Icon(Icons.apartment, color: Colors.black, size: 18),
                ),
                title: const Text('All Properties'),
                trailing: allSelected
                    ? const Icon(Icons.check, color: AppColors.success)
                    : null,
                onTap: () {
                  Navigator.pop(context);
                  onAllSelected?.call(true);
                },
              ),
            for (final p in props)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: (!allSelected && p.id == activeId)
                      ? AppColors.gold
                      : AppColors.background,
                  child: Text(p.prefix,
                      style: TextStyle(
                          color: (!allSelected && p.id == activeId)
                              ? Colors.black
                              : AppColors.gold,
                          fontWeight: FontWeight.w800,
                          fontSize: 12)),
                ),
                title: Text(p.name),
                trailing: (!allSelected && p.id == activeId)
                    ? const Icon(Icons.check, color: AppColors.success)
                    : null,
                onTap: () async {
                  Navigator.pop(context);
                  await AppSettings.instance.switchProperty(p.id!);
                  onAllSelected?.call(false);
                  onChanged();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = allSelected
        ? 'All Properties'
        : (AppSettings.instance.businessName.isEmpty
            ? fallbackTitle
            : AppSettings.instance.businessName);
    return InkWell(
      onTap: () => _open(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          const Icon(Icons.arrow_drop_down, color: AppColors.gold),
        ],
      ),
    );
  }
}
