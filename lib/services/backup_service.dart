import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';

/// Backup export via the share sheet (save to Google Drive, WhatsApp, etc).
/// Restore reads any backup files the app has previously saved into its own
/// documents folder, so no external file-picker dependency is needed.
class BackupService {
  static Future<String> _dbPath() async =>
      p.join(await getDatabasesPath(), 'hoodas_homes.db');

  static Future<Directory> _backupDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/backups');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Saves a timestamped copy into the app's backup folder AND opens the
  /// share sheet so the user can push it to Google Drive / WhatsApp.
  /// Returns false if there is no database yet.
  static Future<bool> exportBackup() async {
    await DBHelper.instance.db; // ensure created + flushed
    final source = File(await _dbPath());
    if (!await source.exists()) return false;

    final stamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
    final dir = await _backupDir();
    final copy =
        await source.copy('${dir.path}/HoodasHomes_Backup_$stamp.db');

    await Share.shareXFiles(
      [XFile(copy.path)],
      text: "Hooda's Homes Manager backup ($stamp)",
    );
    return true;
  }

  /// Lists the app's own saved backups (newest first) as (label, path).
  static Future<List<({String label, String path})>> listBackups() async {
    final dir = await _backupDir();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.db'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return files
        .map((f) => (label: p.basename(f.path), path: f.path))
        .toList();
  }

  /// Opens the system file browser so the user can pick ANY file from anywhere
  /// in their file manager (Downloads, Drive, SD card, etc.) and restores it.
  /// Returns true on success, false if cancelled.
  static Future<bool> browseAndRestore() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: false,
    );
    final path = result?.files.single.path;
    if (path == null) return false;
    final picked = File(path);
    if (!await picked.exists()) return false;
    await DBHelper.instance.close();
    await picked.copy(await _dbPath());
    return true;
  }

  /// Restores from one of the app's own saved backup files.
  static Future<bool> restoreFrom(String path) async {
    final picked = File(path);
    if (!await picked.exists()) return false;
    await DBHelper.instance.close();
    await picked.copy(await _dbPath());
    return true;
  }
}
