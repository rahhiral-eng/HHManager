import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';
import '../web_support/web_support.dart';

/// Backup export via the share sheet (save to Google Drive, WhatsApp, etc).
/// Restore reads any backup files the app has previously saved into its own
/// documents folder, so no external file-picker dependency is needed.
///
/// On the iPhone web app there is no file system: the database lives in the
/// browser, so export reads its bytes and restore writes bytes back.
class BackupService {
  static Future<String> _dbPath() async =>
      p.join(await getDatabasesPath(), 'rentavya.db');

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
    final stamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());

    if (kIsWeb) {
      final bytes = await readWebDatabaseBytes(await _dbPath());
      final name = 'Rentavya_Backup_$stamp.db';
      final file = XFile.fromData(bytes,
          name: name, mimeType: 'application/octet-stream');
      try {
        // In a browser the result is "unavailable" even after a successful
        // share, and share_plus already downloads the file itself when the
        // browser cannot share. So only fall back on an actual error.
        await Share.shareXFiles([file],
            text: "Rentavya backup ($stamp)",
            fileNameOverrides: [name]);
      } catch (_) {
        downloadBytes(bytes, name, 'application/octet-stream');
      }
      return true;
    }

    final source = File(await _dbPath());
    if (!await source.exists()) return false;

    final dir = await _backupDir();
    final copy =
        await source.copy('${dir.path}/Rentavya_Backup_$stamp.db');

    await Share.shareXFiles(
      [XFile(copy.path)],
      text: "Rentavya backup ($stamp)",
    );
    return true;
  }

  /// Lists the app's own saved backups (newest first) as (label, path).
  static Future<List<({String label, String path})>> listBackups() async {
    if (kIsWeb) return const [];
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

  /// True if [bytes] start with the SQLite file header.
  static bool _looksLikeSqlite(Uint8List bytes) {
    const header = 'SQLite format 3';
    if (bytes.length < 100) return false;
    for (var i = 0; i < header.length; i++) {
      if (bytes[i] != header.codeUnitAt(i)) return false;
    }
    return true;
  }

  /// Opens the system file browser so the user can pick ANY file from anywhere
  /// in their file manager (Downloads, Drive, SD card, etc.) and restores it.
  /// Returns true on success, false if cancelled.
  static Future<bool> browseAndRestore() async {
    if (kIsWeb) {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      final bytes = result?.files.single.bytes;
      if (bytes == null || !_looksLikeSqlite(bytes)) return false;
      await DBHelper.instance.close();
      await writeWebDatabaseBytes(await _dbPath(), bytes);
      return true;
    }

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
    if (kIsWeb) return false;
    final picked = File(path);
    if (!await picked.exists()) return false;
    await DBHelper.instance.close();
    await picked.copy(await _dbPath());
    return true;
  }
}
