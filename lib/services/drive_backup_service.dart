import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';

/// Backs up the SQLite database to the SIGNED-IN user's own Google Drive.
///
/// Privacy: uses the `drive.file` scope, so the app can only ever see and
/// touch the backup files IT created - nothing else in the user's Drive.
/// Storage: keeps at most two files - the current backup and one previous
/// copy as a fallback - so backups never pile up.
class DriveBackupService {
  DriveBackupService._();
  static final DriveBackupService instance = DriveBackupService._();

  static const _currentName = 'Rentavya_Backup.db';
  static const _prevName = 'Rentavya_Backup_prev.db';

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: <String>[drive.DriveApi.driveFileScope],
  );

  GoogleSignInAccount? _account;

  /// Email of the signed-in account, or null if signed out.
  String? get signedInEmail => _account?.email;
  String? get signedInName => _account?.displayName;
  bool get isSignedIn => _account != null;

  /// Attempts a silent sign-in (no UI) using a previously granted session.
  /// Safe to call on app start.
  Future<bool> trySilentSignIn() async {
    // The iPhone web app has no Google sign-in (it backs up to a file).
    if (kIsWeb) return false;
    try {
      _account = await _googleSignIn.signInSilently();
      return _account != null;
    } catch (_) {
      return false;
    }
  }

  /// Interactive sign-in (shows the Google account picker / consent).
  Future<bool> signIn() async {
    if (kIsWeb) return false;
    try {
      _account = await _googleSignIn.signIn();
      return _account != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    _account = null;
  }

  /// Signs out and immediately prompts to sign in - possibly with a different
  /// account (the Google picker is shown). Uses disconnect() so the account
  /// picker always appears rather than silently reusing the last account.
  Future<bool> switchAccount() async {
    try {
      await _googleSignIn.disconnect();
    } catch (_) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
    _account = null;
    return signIn();
  }

  Future<drive.DriveApi?> _driveApi() async {
    if (kIsWeb) return null;
    _account ??= await _googleSignIn.signInSilently();
    if (_account == null) return null;
    final client = await _googleSignIn.authenticatedClient();
    if (client == null) return null;
    return drive.DriveApi(client);
  }

  static Future<String> _dbPath() async =>
      p.join(await getDatabasesPath(), 'rentavya.db');

  /// Finds a file the app created on Drive by name; returns its id or null.
  Future<String?> _findFileId(drive.DriveApi api, String name) async {
    final res = await api.files.list(
      q: "name = '$name' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name)',
    );
    final files = res.files;
    if (files == null || files.isEmpty) return null;
    return files.first.id;
  }

  /// Uploads [localFile] as [name], overwriting the existing file of that
  /// name if present (update in place), else creating it.
  Future<void> _uploadOverwrite(
      drive.DriveApi api, File localFile, String name) async {
    final length = await localFile.length();
    final media = drive.Media(localFile.openRead(), length);
    final existingId = await _findFileId(api, name);
    if (existingId != null) {
      await api.files.update(drive.File(), existingId, uploadMedia: media);
    } else {
      final meta = drive.File()..name = name;
      await api.files.create(meta, uploadMedia: media);
    }
  }

  /// Backs up the database to Drive. Rotates the current backup into the
  /// "previous" slot first, so at most two files ever exist.
  /// Returns true on success.
  Future<bool> backup() async {
    final api = await _driveApi();
    if (api == null) return false;

    await DBHelper.instance.db; // ensure the DB file exists and is flushed
    final dbFile = File(await _dbPath());
    if (!await dbFile.exists()) return false;

    // 1. Rotate: copy the existing current backup's content into "prev".
    //    (Server-side: download current, re-upload as prev. If there's no
    //    current yet, skip - first backup has no history.)
    try {
      final currentId = await _findFileId(api, _currentName);
      if (currentId != null) {
        final media = await api.files.get(currentId,
                downloadOptions: drive.DownloadOptions.fullMedia)
            as drive.Media;
        // Buffer to a temp file, then upload as prev.
        final tmp = File(
            '${(await getTemporaryDirectory()).path}/rentavya_prev_tmp.db');
        final sink = tmp.openWrite();
        await media.stream.pipe(sink);
        await sink.close();
        await _uploadOverwrite(api, tmp, _prevName);
        if (await tmp.exists()) await tmp.delete();
      }
    } catch (_) {
      // Rotation is best-effort; a failure here shouldn't block the backup.
    }

    // 2. Upload the fresh database as the current backup.
    await _uploadOverwrite(api, dbFile, _currentName);
    return true;
  }

  /// The two restorable backups present on Drive (current + previous), as
  /// (label, fileId). Newest (current) first.
  Future<List<({String label, String id})>> listRemoteBackups() async {
    final api = await _driveApi();
    if (api == null) return const [];
    final out = <({String label, String id})>[];
    final curId = await _findFileId(api, _currentName);
    if (curId != null) out.add((label: 'Latest backup', id: curId));
    final prevId = await _findFileId(api, _prevName);
    if (prevId != null) out.add((label: 'Previous backup', id: prevId));
    return out;
  }

  /// Downloads the given Drive file id and restores it over the local DB.
  Future<bool> restoreFromDrive(String fileId) async {
    final api = await _driveApi();
    if (api == null) return false;
    final media = await api.files
            .get(fileId, downloadOptions: drive.DownloadOptions.fullMedia)
        as drive.Media;

    final tmp =
        File('${(await getTemporaryDirectory()).path}/rentavya_restore.db');
    final sink = tmp.openWrite();
    await media.stream.pipe(sink);
    await sink.close();

    if (!await tmp.exists() || await tmp.length() == 0) return false;
    await DBHelper.instance.close();
    await tmp.copy(await _dbPath());
    if (await tmp.exists()) await tmp.delete();
    return true;
  }
}
