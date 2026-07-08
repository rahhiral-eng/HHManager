import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// Business Settings: global brand + owner details only.
/// Per-property branding (name, address, logo, QR, UPI) lives in the
/// property form under Manage Properties.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final s = AppSettings.instance;

  late final TextEditingController _brand =
      TextEditingController(text: s.brandName);
  late final TextEditingController _owner =
      TextEditingController(text: s.owner);
  late final TextEditingController _phone =
      TextEditingController(text: s.phone);
  late final TextEditingController _pan =
      TextEditingController(text: s.panNumber);

  @override
  void dispose() {
    for (final c in [_brand, _owner, _phone, _pan]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    await s.saveOwnerDetails(
      brandName: _brand.text,
      owner: _owner.text,
      phone: _phone.text,
      panNumber: _pan.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Owner details saved.')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Owner Details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'These details are shared across all your properties. '
            'Each property\'s own name, address, logo, and payment QR are '
            'set under Manage Properties.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 16),
          _field(_brand, 'Brand Name (e.g. Hooda Housings)'),
          _field(_owner, 'Owner Name'),
          _field(_phone, 'Phone Number',
              keyboard: TextInputType.phone),
          _field(_pan, 'PAN Number (Shown On Bills)'),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save Settings'),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label,
          {TextInputType? keyboard}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: keyboard,
          decoration: InputDecoration(labelText: label),
        ),
      );
}
