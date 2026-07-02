import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';

/// Export/restore of the SQLite database. Export opens the system share
/// sheet, so the user can save the file straight to Google Drive,
/// WhatsApp it to themselves, etc.
class BackupService {
  static Future<String> _dbPath() async =>
      p.join(await getDatabasesPath(), 'hoodas_homes.db');

  /// Exports the database via the share sheet. Returns false if there is
  /// no data to export yet.
  static Future<bool> exportBackup() async {
    // Make sure the database exists and all writes are flushed.
    await DBHelper.instance.db;
    final source = File(await _dbPath());
    if (!await source.exists()) return false;

    final stamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
    final dir = await getTemporaryDirectory();
    final copy =
        await source.copy('${dir.path}/HoodasHomes_Backup_$stamp.db');

    await Share.shareXFiles(
      [XFile(copy.path)],
      text: 'Hooda\'s Homes Manager backup ($stamp)',
    );
    return true;
  }

  /// Lets the user pick a backup file and replaces the current database.
  /// Returns true on success.
  static Future<bool> restoreBackup() async {
    final result = await FilePicker.platform.pickFiles();
    final path = result?.files.single.path;
    if (path == null) return false;

    final picked = File(path);
    if (!await picked.exists()) return false;

    // Close the current database before overwriting the file.
    await DBHelper.instance.close();
    await picked.copy(await _dbPath());
    // Next db access reopens the restored file.
    return true;
  }
}
