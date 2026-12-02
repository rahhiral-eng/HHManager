import 'dart:js_interop';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:web/web.dart' as web;

/// Points sqflite at the browser SQLite engine (WebAssembly, stored in the
/// browser's IndexedDB). Runs on the page itself, not in a shared worker:
/// a home-screen app has one window, and older iPhones lack shared workers.
/// Must run before the first database call.
void initWebDatabase() {
  databaseFactory = databaseFactoryFfiWebNoWebWorker;
}

/// Reloads the web app so it re-opens a freshly restored database.
void reloadWebApp() {
  web.window.location.reload();
}

/// Saves bytes as a file through the browser. On iPhone Safari this opens the
/// file preview, from where it can be saved to Files or shared.
void downloadBytes(Uint8List bytes, String fileName, String mimeType) {
  final blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(
      const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}

/// The whole browser-stored database as SQLite file bytes (for a backup).
Future<Uint8List> readWebDatabaseBytes(String path) =>
    databaseFactoryFfiWebNoWebWorker.readDatabaseBytes(path);

/// Replaces the browser-stored database with SQLite file bytes (a restore).
Future<void> writeWebDatabaseBytes(String path, Uint8List bytes) =>
    databaseFactoryFfiWebNoWebWorker.writeDatabaseBytes(path, bytes);
