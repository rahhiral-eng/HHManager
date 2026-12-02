import 'dart:typed_data';

/// Android / native: nothing to do, sqflite uses its normal native database.
void initWebDatabase() {}

/// Android / native: not used (the app asks the user to restart instead).
void reloadWebApp() {}

/// Android / native: not used (files are shared through the share sheet).
void downloadBytes(Uint8List bytes, String fileName, String mimeType) {}

/// Android / native: not used (the database is a real file there).
Future<Uint8List> readWebDatabaseBytes(String path) =>
    throw UnsupportedError('web only');

/// Android / native: not used (the database is a real file there).
Future<void> writeWebDatabaseBytes(String path, Uint8List bytes) =>
    throw UnsupportedError('web only');
