// Car photos are kept on this phone only, never uploaded.
//
// Each photo is a file in the app's own folder, named after the car's id:
// <app documents>/car_photos/<vehicleId>.jpg. Uninstalling the app removes
// them.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

abstract class PhotoStore {
  Future<Uint8List?> load(String vehicleId);

  /// Saves the photo, or deletes it when [bytes] is null.
  Future<void> save(String vehicleId, Uint8List? bytes);
}

/// Files on the phone. Null on the web, which has no app folder.
PhotoStore? createPhotoStore() => kIsWeb ? null : FilePhotoStore();

class FilePhotoStore implements PhotoStore {
  FilePhotoStore([this._dir]);

  Directory? _dir;

  Future<File> _file(String vehicleId) async {
    final dir = _dir ??= Directory(
      '${(await getApplicationDocumentsDirectory()).path}/car_photos',
    );
    // Ids come from the app or Firestore; keep only safe file-name characters.
    final name = vehicleId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return File('${dir.path}/$name.jpg');
  }

  @override
  Future<Uint8List?> load(String vehicleId) async {
    final f = await _file(vehicleId);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<void> save(String vehicleId, Uint8List? bytes) async {
    final f = await _file(vehicleId);
    if (bytes == null) {
      if (await f.exists()) await f.delete();
      return;
    }
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes, flush: true);
  }
}

/// Keeps photos in memory. For tests.
class MemoryPhotoStore implements PhotoStore {
  final files = <String, Uint8List>{};
  int writes = 0;

  @override
  Future<Uint8List?> load(String vehicleId) async => files[vehicleId];

  @override
  Future<void> save(String vehicleId, Uint8List? bytes) async {
    writes++;
    if (bytes == null) {
      files.remove(vehicleId);
    } else {
      files[vehicleId] = bytes;
    }
  }
}
