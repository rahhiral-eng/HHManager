import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/db_helper.dart';

/// App-wide, editable business settings: branding (name/address/owner/phone),
/// logo & payment-QR images, UPI id, and the theme choice. Backed by the
/// settings table (text values) plus two image files in app storage.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  String businessName = "Hooda's Homes";
  String tagline = 'COMFORT. TRUST. HOME.';
  String owner = 'Ramesh Kumar Hooda';
  String phone = '+91 92121 52250';
  String address = 'Rangpuri, South West Delhi, New Delhi - 110037';
  String upiId = '';
  String panNumber = '';
  String themeMode = 'dark'; // 'dark' | 'light'
  double fontScale = 1.0; // 0.85 .. 1.3

  String? logoPath; // absolute path to custom logo, or null -> asset
  String? qrPath; // absolute path to payment QR image, or null

  bool _loaded = false;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    final s = await DBHelper.instance.getSettings();
    businessName = s['business_name'] ?? businessName;
    tagline = s['tagline'] ?? tagline;
    owner = s['owner'] ?? owner;
    phone = s['phone'] ?? phone;
    address = s['address'] ?? address;
    upiId = s['upi_id'] ?? upiId;
    panNumber = s['pan_number'] ?? panNumber;
    themeMode = s['theme_mode'] ?? themeMode;
    fontScale = double.tryParse(s['font_scale'] ?? '') ?? 1.0;
    logoPath = (s['logo_path'] ?? '').isEmpty ? null : s['logo_path'];
    qrPath = (s['qr_path'] ?? '').isEmpty ? null : s['qr_path'];
    _loaded = true;
    notifyListeners();
  }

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
    this.owner = owner.trim();
    this.phone = phone.trim();
    this.address = address.trim();
    this.upiId = upiId.trim();
    this.panNumber = panNumber.trim();
    await DBHelper.instance.setSetting('business_name', this.businessName);
    await DBHelper.instance.setSetting('tagline', this.tagline);
    await DBHelper.instance.setSetting('owner', this.owner);
    await DBHelper.instance.setSetting('phone', this.phone);
    await DBHelper.instance.setSetting('address', this.address);
    await DBHelper.instance.setSetting('upi_id', this.upiId);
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

  Future<Directory> _brandDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/branding');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Copies a picked image into app storage and records it as the logo.
  /// Uses a unique filename each time so Flutter's image cache never shows a
  /// stale previous logo, and deletes the old file to save space.
  Future<void> setLogoFromFile(String sourcePath) async {
    final dir = await _brandDir();
    final ext = p.extension(sourcePath);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dest = File('${dir.path}/logo_$stamp$ext');
    await File(sourcePath).copy(dest.path);
    // Remove previous logo file if any.
    final old = logoPath;
    if (old != null && old != dest.path && File(old).existsSync()) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
    logoPath = dest.path;
    await DBHelper.instance.setSetting('logo_path', dest.path);
    notifyListeners();
  }

  Future<void> setQrFromFile(String sourcePath) async {
    final dir = await _brandDir();
    final ext = p.extension(sourcePath);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dest = File('${dir.path}/qr_$stamp$ext');
    await File(sourcePath).copy(dest.path);
    final old = qrPath;
    if (old != null && old != dest.path && File(old).existsSync()) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
    qrPath = dest.path;
    await DBHelper.instance.setSetting('qr_path', dest.path);
    notifyListeners();
  }

  Future<void> clearQr() async {
    qrPath = null;
    await DBHelper.instance.setSetting('qr_path', '');
    notifyListeners();
  }
}
