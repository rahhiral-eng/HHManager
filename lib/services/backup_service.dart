import 'dart:io';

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

  /// Lists backup files (newest first) as (label, path). Looks in the app's
  /// own backup folder AND common device folders (Downloads, and the public
  /// storage root) so a backup downloaded from Drive/WhatsApp shows up here
  /// without needing a file-picker dependency.
  static Future<List<({String label, String path})>> listBackups() async {
    final seen = <String>{};
    final result = <({String label, String path})>[];

    final dirsToScan = <Directory>[await _backupDir()];

    // Common Android external locations where downloads land.
    for (final path in [
      '/storage/emulated/0/Download',
      '/storage/emulated/0/Downloads',
      '/storage/emulated/0/Documents',
      '/storage/emulated/0/Download/Hooda',
    ]) {
      final d = Directory(path);
      if (await d.exists()) dirsToScan.add(d);
    }

    // Also try the app's external storage dir and its parents.
    try {
      final ext = await getExternalStorageDirectory();
      if (ext != null && await ext.exists()) dirsToScan.add(ext);
    } catch (_) {}

    for (final dir in dirsToScan) {
      List<FileSystemEntity> entries;
      try {
        entries = dir.listSync();
      } catch (_) {
        continue; // permission or access issue; skip quietly
      }
      for (final e in entries.whereType<File>()) {
        final name = p.basename(e.path);
        // Accept our own backups, or any .db that looks like a backup.
        final isBackup = name.endsWith('.db') &&
            (name.contains('HoodasHomes') ||
                name.contains('Backup') ||
                name.contains('hoodas'));
        if (!isBackup) continue;
        if (seen.contains(name)) continue;
        seen.add(name);
        result.add((label: name, path: e.path));
      }
    }

    result.sort((a, b) => b.label.compareTo(a.label));
    return result;
  }

  /// Restores from one of the local backup files.
  static Future<bool> restoreFrom(String path) async {
    final picked = File(path);
    if (!await picked.exists()) return false;
    await DBHelper.instance.close();
    await picked.copy(await _dbPath());
    return true;
  }
}
