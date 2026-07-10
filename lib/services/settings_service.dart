import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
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
  String brandName = 'My Brand';
  String owner = '';
  String phone = '';
  String panNumber = '';
  String themeMode = 'light'; // 'light' | 'dark' | 'system'
  // In 'system' mode this mirrors the OS brightness, set from the root widget
  // so AppColors and the MaterialApp theme always agree.
  bool systemDark = false;
  String backupFrequency = 'weekly'; // 'manual' | 'daily' | 'weekly' | 'monthly'
  String lastDriveBackup = ''; // ISO timestamp of the last successful Drive backup
  double fontScale = 1.0; // 0.85 .. 1.3

  // Active-property branding (mirrors the active property row)
  int activePropertyId = 0;
  String businessName = 'My Property';
  String tagline = 'COMFORT. TRUST. HOME.';
  String address = '';
  String upiId = '';
  String? logoPath;
  String? qrPath;
  String logoData = ''; // base64; primary source that survives DB backup
  String qrData = '';

  bool _loaded = false;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    final s = await DBHelper.instance.getSettings();
    brandName = s['brand_name'] ?? brandName;
    owner = s['owner'] ?? owner;
    phone = s['phone'] ?? phone;
    panNumber = s['pan_number'] ?? panNumber;
    themeMode = s['theme_mode'] ?? themeMode;
    // Seed the OS brightness now so 'system' mode is correct on the very first
    // frame, before the root widget's builder runs.
    systemDark = WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
    backupFrequency = s['backup_frequency'] ?? backupFrequency;
    lastDriveBackup = s['last_drive_backup'] ?? lastDriveBackup;
    fontScale = double.tryParse(s['font_scale'] ?? '') ?? 1.0;

    activePropertyId = await DBHelper.instance.activePropertyId();
    // If no active property is set (fresh install) but properties exist
    // (e.g. after a restore), adopt the first one.
    if (activePropertyId == 0) {
      final props = await DBHelper.instance.getProperties();
      if (props.isNotEmpty) {
        activePropertyId = props.first.id!;
        await DBHelper.instance.setActiveProperty(activePropertyId);
      }
    }
    await _loadActivePropertyBranding();

    _loaded = true;
    notifyListeners();
  }

  /// True when the user has not added any property yet.
  Future<bool> hasNoProperty() async =>
      (await DBHelper.instance.getProperties()).isEmpty;

  Future<void> _loadActivePropertyBranding() async {
    final prop = activePropertyId == 0
        ? null
        : await DBHelper.instance.getProperty(activePropertyId);
    if (prop != null) {
      businessName = prop.name;
      tagline = prop.tagline;
      address = prop.address;
      upiId = prop.upiId;
      logoPath = prop.logoPath.isEmpty ? null : prop.logoPath;
      qrPath = prop.qrPath.isEmpty ? null : prop.qrPath;
      logoData = prop.logoData;
      qrData = prop.qrData;
    } else {
      // No active property yet.
      businessName = '';
      tagline = '';
      address = '';
      upiId = '';
      logoPath = null;
      qrPath = null;
      logoData = '';
      qrData = '';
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

  /// Saves global owner details: brand name, owner, phone, PAN.
  /// (Per-property name/tagline/address/UPI/logo/QR are edited in the
  /// property form, not here.)
  Future<void> saveOwnerDetails({
    required String brandName,
    required String owner,
    required String phone,
    required String panNumber,
  }) async {
    this.brandName = brandName.trim();
    this.owner = owner.trim();
    this.phone = phone.trim();
    this.panNumber = panNumber.trim();
    await DBHelper.instance.setSetting('brand_name', this.brandName);
    await DBHelper.instance.setSetting('owner', this.owner);
    await DBHelper.instance.setSetting('phone', this.phone);
    await DBHelper.instance.setSetting('pan_number', this.panNumber);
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

  /// Called when the OS light/dark setting changes. Updates the cached
  /// brightness and notifies listeners so every screen (not just ThemeData
  /// consumers) rebuilds with the new theme immediately.
  void refreshBrightness() {
    systemDark =
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark;
    notifyListeners();
  }

  Future<void> setBackupFrequency(String freq) async {
    backupFrequency = freq;
    await DBHelper.instance.setSetting('backup_frequency', freq);
    notifyListeners();
  }

  Future<void> markBackedUpNow() async {
    lastDriveBackup = DateTime.now().toIso8601String();
    await DBHelper.instance.setSetting('last_drive_backup', lastDriveBackup);
    notifyListeners();
  }

  /// Whether an automatic backup is due based on the chosen frequency.
  /// 'manual' is never due automatically.
  bool get isBackupDue {
    if (backupFrequency == 'manual') return false;
    if (lastDriveBackup.isEmpty) return true;
    final last = DateTime.tryParse(lastDriveBackup);
    if (last == null) return true;
    final days = DateTime.now().difference(last).inDays;
    switch (backupFrequency) {
      case 'daily':
        return days >= 1;
      case 'monthly':
        return days >= 30;
      case 'weekly':
      default:
        return days >= 7;
    }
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
    logoData = base64Encode(await dest.readAsBytes());
    final prop = await DBHelper.instance.getProperty(activePropertyId);
    if (prop != null) {
      await DBHelper.instance
          .updateProperty(prop.copyWith(logoPath: dest.path, logoData: logoData));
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
    qrData = base64Encode(await dest.readAsBytes());
    final prop = await DBHelper.instance.getProperty(activePropertyId);
    if (prop != null) {
      await DBHelper.instance
          .updateProperty(prop.copyWith(qrPath: dest.path, qrData: qrData));
    }
    notifyListeners();
  }

  Future<void> clearQr() async {
    qrPath = null;
    qrData = '';
    final prop = await DBHelper.instance.getProperty(activePropertyId);
    if (prop != null) {
      await DBHelper.instance
          .updateProperty(prop.copyWith(qrPath: '', qrData: ''));
    }
    notifyListeners();
  }
}
