import 'package:flutter/material.dart';

import '../services/share_service.dart';
import '../theme/app_theme.dart';

/// Shows a bottom sheet asking PDF or Image. Returns the chosen format,
/// or null if dismissed.
Future<BillFormat?> pickBillFormat(BuildContext context) {
  return showModalBottomSheet<BillFormat>(
    context: context,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Share as',
              style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _choice(
                    context,
                    icon: Icons.picture_as_pdf_outlined,
                    label: 'PDF',
                    format: BillFormat.pdf,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _choice(
                    context,
                    icon: Icons.image_outlined,
                    label: 'Image',
                    format: BillFormat.image,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _choice(BuildContext context,
    {required IconData icon,
    required String label,
    required BillFormat format}) {
  return InkWell(
    onTap: () => Navigator.pop(context, format),
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold.withOpacity(0.5)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.gold, size: 34),
          const SizedBox(height: 8),
          Text(label,
              style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    ),
  );
}
