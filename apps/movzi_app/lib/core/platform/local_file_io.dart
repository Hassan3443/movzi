import 'dart:io';

/// True while the captured file is still on disk.
///
/// The OS clears the app cache, and a proof of delivery that lost its photos
/// must not be sent as though they were there.
bool localFileExists(String path) => File(path).existsSync();

/// The captured file's bytes, for a multipart upload.
Future<List<int>> readLocalFileBytes(String path) => File(path).readAsBytes();
