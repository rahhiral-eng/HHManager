import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// Lists all properties, lets the owner switch the active one, add new ones,
/// edit, or delete. Per-property branding (name, address, UPI, prefix) lives
/// here; owner and PAN are global (edited in Business Settings).
class PropertiesScreen extends StatefulWidget {
  const PropertiesScreen({super.key});

  @override
  State<PropertiesScreen> createState() => _PropertiesScreenState();
}

class _PropertiesScreenState extends State<PropertiesScreen> {
  List<Property> _properties = const [];
  int _activeId = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final props = await DBHelper.instance.getProperties();
    final active = await DBHelper.instance.activePropertyId();
    if (!mounted) return;
    setState(() {
      _properties = props;
      _activeId = active;
      _loading = false;
    });
  }

  Future<void> _edit({Property? property}) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PropertyFormScreen(property: property),
    ));
    if (saved == true) {
      await AppSettings.instance.refreshActiveProperty();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Property saved.')));
    }
  }

  Future<void> _delete(Property p) async {
    if (_properties.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('You must keep at least one property.')));
      return;
    }
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${p.name}?'),
        content: const Text(
            'This permanently deletes the property AND all its rooms, '
            'bills, and payments. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    final ok = await DBHelper.instance.deleteProperty(p.id!);
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('You must keep at least one property.')));
      return;
    }
    // If we deleted the active one, switch to the first remaining.
    final active = await DBHelper.instance.activePropertyId();
    final remaining = await DBHelper.instance.getProperties();
    if (!remaining.any((x) => x.id == active) && remaining.isNotEmpty) {
      await AppSettings.instance.switchProperty(remaining.first.id!);
    } else {
      await AppSettings.instance.refreshActiveProperty();
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Properties')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        backgroundColor: AppColors.gold,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Property'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.gold))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final p in _properties)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: p.id == _activeId
                            ? AppColors.gold
                            : AppColors.background,
                        child: Text(
                          p.prefix,
                          style: TextStyle(
                            color: p.id == _activeId
                                ? Colors.white
                                : AppColors.gold,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      title: Text(p.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        p.id == _activeId
                            ? 'Active • ${p.address.isEmpty ? "No address" : p.address}'
                            : (p.address.isEmpty ? 'No address' : p.address),
                        style: TextStyle(
                          color: p.id == _activeId
                              ? AppColors.success
                              : AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'edit') _edit(property: p);
                          if (v == 'delete') _delete(p);
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                              value: 'edit', child: Text('Edit')),
                          const PopupMenuItem(
                              value: 'delete', child: Text('Delete')),
                        ],
                      ),
                      onTap: () => _edit(property: p),
                    ),
                  ),
                const SizedBox(height: 80),
              ],
            ),
    );
  }
}

/// Add / edit a single property's details.
class PropertyFormScreen extends StatefulWidget {
  final Property? property;
  const PropertyFormScreen({super.key, this.property});

  @override
  State<PropertyFormScreen> createState() => _PropertyFormScreenState();
}

class _PropertyFormScreenState extends State<PropertyFormScreen> {
  bool get isEdit => widget.property != null;

  late final _name =
      TextEditingController(text: widget.property?.name ?? '');
  late final _address =
      TextEditingController(text: widget.property?.address ?? '');
  late final _upi =
      TextEditingController(text: widget.property?.upiId ?? '');
  late final _prefix =
      TextEditingController(text: widget.property?.prefix ?? '');

  late String? _logoPath = (widget.property?.logoPath ?? '').isEmpty
      ? null
      : widget.property!.logoPath;
  late String? _qrPath =
      (widget.property?.qrPath ?? '').isEmpty ? null : widget.property!.qrPath;
  late String _logoData = widget.property?.logoData ?? '';
  late String _qrData = widget.property?.qrData ?? '';

  final _picker = ImagePicker();

  /// Picks an image and returns (file path, base64 data). On the iPhone web
  /// app there is no file system, so the path is empty and only the base64
  /// copy (stored in the database) is kept.
  Future<({String path, String data})?> _pickImage(String kind) async {
    if (kIsWeb) {
      final x = await _picker.pickImage(source: ImageSource.gallery);
      if (x == null) return null;
      return (path: '', data: base64Encode(await x.readAsBytes()));
    }
    final path = await _pickImageFile(kind);
    if (path == null) return null;
    return (path: path, data: base64Encode(await File(path).readAsBytes()));
  }

  Future<String?> _pickImageFile(String kind) async {
    final x = await _picker.pickImage(source: ImageSource.gallery);
    if (x == null) return null;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/branding');
    if (!await dir.exists()) await dir.create(recursive: true);
    final ext = p.extension(x.path);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dest = File('${dir.path}/${kind}_$stamp$ext');
    await File(x.path).copy(dest.path);
    return dest.path;
  }

  @override
  void dispose() {
    for (final c in [_name, _address, _upi, _prefix]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Property name is required.')));
      return;
    }
    var prefix = _prefix.text.trim().toUpperCase();
    if (prefix.isEmpty) {
      // Derive from name initials.
      final words = name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
      prefix = words.isEmpty
          ? 'HH'
          : words.length == 1
              ? words.first
                  .substring(0, words.first.length >= 2 ? 2 : 1)
                  .toUpperCase()
              : (words.first[0] + words.elementAt(1)[0]).toUpperCase();
    }

    if (isEdit) {
      await DBHelper.instance.updateProperty(widget.property!.copyWith(
        name: name,
        tagline: widget.property?.tagline ?? "",
        address: _address.text.trim(),
        upiId: _upi.text.trim(),
        prefix: prefix,
        logoPath: _logoPath ?? '',
        qrPath: _qrPath ?? '',
        logoData: _logoData,
        qrData: _qrData,
      ));
    } else {
      await DBHelper.instance.insertProperty(Property(
        name: name,
        tagline: widget.property?.tagline ?? "",
        address: _address.text.trim(),
        upiId: _upi.text.trim(),
        prefix: prefix,
        logoPath: _logoPath ?? '',
        qrPath: _qrPath ?? '',
        logoData: _logoData,
        qrData: _qrData,
      ));
    }
    // Note: refreshing the active property is handled by the caller (_edit)
    // AFTER this screen pops, so the pop is never skipped by an unmount.
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:
          AppBar(title: Text(isEdit ? 'Edit Property' : 'Add Property')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field(_name, 'Property Name'),
          _field(_address, 'Address'),
          _field(_upi, 'UPI ID (For This Property)'),
          _field(_prefix, 'Bill Prefix (e.g. HH, DH) - Auto If Blank'),
          const SizedBox(height: 12),
          const Text('Property Logo & Payment QR',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Logo: square, 512 x 512 px. QR: square, 500 x 500 px or larger. '
            'These appear on this property\'s bills.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _imageBox('Logo', _logoPath, _logoData, () async {
                final picked = await _pickImage('logo');
                if (picked != null) {
                  setState(() {
                    _logoPath = picked.path.isEmpty ? null : picked.path;
                    _logoData = picked.data;
                  });
                }
              }),
              const SizedBox(width: 16),
              _imageBox('Payment QR', _qrPath, _qrData, () async {
                final picked = await _pickImage('qr');
                if (picked != null) {
                  setState(() {
                    _qrPath = picked.path.isEmpty ? null : picked.path;
                    _qrData = picked.data;
                  });
                }
              }),
            ],
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(isEdit ? 'Save Changes' : 'Add Property'),
          ),
        ],
      ),
    );
  }

  Widget _imageBox(String label, String? path, String data, VoidCallback onTap) {
    Widget preview;
    if (!kIsWeb && path != null && File(path).existsSync()) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(File(path), fit: BoxFit.contain),
      );
    } else if (data.isNotEmpty) {
      // File missing (e.g. after a restore) but the image survived in the DB.
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(base64Decode(data), fit: BoxFit.contain),
      );
    } else {
      preview = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_photo_alternate_outlined,
                color: AppColors.gold),
            const SizedBox(height: 4),
            Text('Tap To Set',
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 11)),
          ],
        ),
      );
    }
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          InkWell(
            onTap: onTap,
            child: Container(
              height: 110,
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.gold.withOpacity(0.4)),
              ),
              child: preview,
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          decoration: InputDecoration(labelText: label),
        ),
      );
}
