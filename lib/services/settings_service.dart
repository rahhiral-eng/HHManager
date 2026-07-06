import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/db_helper.dart';
import '../models/models.dart';

/// App-wide settings. Owner, phone, PAN, theme, and font size are GLOBAL.
/// Name, tagline, address, UPI, logo, and QR are per-PROPERTY and reflect the
/// currently active property (so existing bill-rendering code that reads these
/// fields shows the active property's branding).
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  // Global
  String owner = 'Ramesh Kumar Hooda';
  String phone = '+91 92121 52250';
  String panNumber = '';
  String themeMode = 'dark'; // 'dark' | 'light'
  double fontScale = 1.0; // 0.85 .. 1.3

  // Active-property branding (mirrors the active property row)
  int activePropertyId = 0;
  String businessName = "Hooda's Homes";
  String tagline = 'COMFORT. TRUST. HOME.';
  String address = '';
  String upiId = '';
  String? logoPath;
  String? qrPath;

  bool _loaded = false;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    final s = await DBHelper.instance.getSettings();
    owner = s['owner'] ?? owner;
    phone = s['phone'] ?? phone;
    panNumber = s['pan_number'] ?? panNumber;
    themeMode = s['theme_mode'] ?? themeMode;
    fontScale = double.tryParse(s['font_scale'] ?? '') ?? 1.0;

    activePropertyId = await DBHelper.instance.activePropertyId();
    await _loadActivePropertyBranding();

    _loaded = true;
    notifyListeners();
  }

  Future<void> _loadActivePropertyBranding() async {
    final prop = await DBHelper.instance.getProperty(activePropertyId);
    if (prop != null) {
      businessName = prop.name;
      tagline = prop.tagline;
      address = prop.address;
      upiId = prop.upiId;
      logoPath = prop.logoPath.isEmpty ? null : prop.logoPath;
      qrPath = prop.qrPath.isEmpty ? null : prop.qrPath;
    }
  }

  /// Switch which property is active, and reload its branding.
  Future<void> switchProperty(int id) async {
    activePropertyId = id;
    await DBHelper.instance.setActiveProperty(id);
    await _loadActivePropertyBranding();
    notifyListeners();
  }

  /// Re-read the active property (after it was edited elsewhere).
  Future<void> refreshActiveProperty() async {
    await _loadActivePropertyBranding();
    notifyListeners();
  }

  /// Saves branding: name/tagline/address/upi to the ACTIVE property;
  /// owner/phone/pan to global settings.
  Future<void> saveBranding({
    required String businessName,
    required String tagline,
    required String owner,
    required String phone,
    required String address,
    required String upiId,
    required String panNumber,
  }) async {
    this.businessName = businessName.trim();
    this.tagline = tagline.trim();
    this.address = address.trim();
    this.upiId = upiId.trim();
    this.owner = owner.trim();
    this.phone = phone.trim();
    this.panNumber = panNumber.trim();

    // Global
    await DBHelper.instance.setSetting('owner', this.owner);
    await DBHelper.instance.setSetting('phone', this.phone);
    await DBHelper.instance.setSetting('pan_number', this.panNumber);

    // Per-property
    final prop = await DBHelper.instance.getProperty(activePropertyId);
    if (prop != null) {
      await DBHelper.instance.updateProperty(prop.copyWith(
        name: this.businessName,
        tagline: this.tagline,
        address: this.address,
        upiId: this.upiId,
      ));
    }
    notifyListeners();
  }

  Future<void> setFontScale(double scale) async {
    fontScale = scale;
    await DBHelper.instance.setSetting('font_scale', scale.toString());
    notifyListeners();
  }

  Future<void> setThemeMode(String mode) async {
    themeMode = mode;
    await DBHelper.instance.setSetting('theme_mode', mode);
    notifyListeners();
  }

  Future<Directory> _brandDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/branding');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Saves a new logo to the ACTIVE property (unique filename to bust cache).
  Future<void> setLogoFromFile(String sourcePath) async {
    final dir = await _brandDir();
    final ext = p.extension(sourcePath);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dest = File('${dir.path}/logo_${activePropertyId}_$stamp$ext');
    await File(sourcePath).copy(dest.path);
    final old = logoPath;
    if (old != null && old != dest.path && File(old).existsSync()) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
    logoPath = dest.path;
    final prop = await DBHelper.instance.getProperty(activePropertyId);
    if (prop != null) {
      await DBHelper.instance
          .updateProperty(prop.copyWith(logoPath: dest.path));
    }
    notifyListeners();
  }

  Future<void> setQrFromFile(String sourcePath) async {
    final dir = await _brandDir();
    final ext = p.extension(sourcePath);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dest = File('${dir.path}/qr_${activePropertyId}_$stamp$ext');
    await File(sourcePath).copy(dest.path);
    final old = qrPath;
    if (old != null && old != dest.path && File(old).existsSync()) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
    qrPath = dest.path;
    final prop = await DBHelper.instance.getProperty(activePropertyId);
    if (prop != null) {
      await DBHelper.instance.updateProperty(prop.copyWith(qrPath: dest.path));
    }
    notifyListeners();
  }

  Future<void> clearQr() async {
    qrPath = null;
    final prop = await DBHelper.instance.getProperty(activePropertyId);
    if (prop != null) {
      await DBHelper.instance.updateProperty(prop.copyWith(qrPath: ''));
    }
    notifyListeners();
  }
}
