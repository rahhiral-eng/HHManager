import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/settings_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final s = AppSettings.instance;
  late final TextEditingController _name =
      TextEditingController(text: s.businessName);
  late final TextEditingController _tagline =
      TextEditingController(text: s.tagline);
  late final TextEditingController _owner =
      TextEditingController(text: s.owner);
  late final TextEditingController _phone =
      TextEditingController(text: s.phone);
  late final TextEditingController _address =
      TextEditingController(text: s.address);
  late final TextEditingController _upi =
      TextEditingController(text: s.upiId);

  @override
  void dispose() {
    for (final c in [_name, _tagline, _owner, _phone, _address, _upi]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    await s.saveBranding(
      businessName: _name.text,
      tagline: _tagline.text,
      owner: _owner.text,
      phone: _phone.text,
      address: _address.text,
      upiId: _upi.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Settings saved.')));
  }

  Future<void> _pickLogo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null) return;
    await s.setLogoFromFile(x.path);
    setState(() {});
  }

  Future<void> _pickQr() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null) return;
    await s.setQrFromFile(x.path);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Business settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Theme toggle
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Theme',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'dark', label: Text('Dark')),
                      ButtonSegment(value: 'light', label: Text('Light')),
                    ],
                    selected: {s.themeMode},
                    onSelectionChanged: (sel) =>
                        s.setThemeMode(sel.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Logo + QR
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Branding images',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _imageBox('Logo', s.logoPath, _pickLogo,
                          fallbackAsset: 'assets/logo.png'),
                      const SizedBox(width: 16),
                      _imageBox('Payment QR', s.qrPath, _pickQr),
                    ],
                  ),
                  if (s.qrPath != null)
                    TextButton.icon(
                      onPressed: () async {
                        await s.clearQr();
                        setState(() {});
                      },
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Remove QR'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _field(_name, 'Business / house name'),
          _field(_tagline, 'Tagline (e.g. COMFORT. TRUST. HOME.)'),
          _field(_owner, 'Owner name'),
          _field(_phone, 'Phone'),
          _field(_address, 'Address'),
          _field(_upi, 'UPI ID (for text bills & QR link)'),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save settings'),
          ),
        ],
      ),
    );
  }

  Widget _imageBox(String label, String? path, VoidCallback onTap,
      {String? fallbackAsset}) {
    Widget preview;
    if (path != null && File(path).existsSync()) {
      preview = Image.file(File(path), fit: BoxFit.contain);
    } else if (fallbackAsset != null) {
      preview = Image.asset(fallbackAsset, fit: BoxFit.contain);
    } else {
      preview = Icon(Icons.add_photo_alternate_outlined,
          color: AppColors.textSecondary, size: 32);
    }
    return Expanded(
      child: Column(
        children: [
          Text(label,
              style: TextStyle(
                  color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 6),
          InkWell(
            onTap: onTap,
            child: Container(
              height: 90,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: preview,
            ),
          ),
          TextButton(onPressed: onTap, child: const Text('Change')),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}
