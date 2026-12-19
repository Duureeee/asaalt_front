import 'dart:io';
import 'dart:typed_data';

import 'package:asaaltv2/app_state.dart';
import 'package:asaaltv2/data/photo_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a picked photo is kept and comes back on the next launch', (
    t,
  ) async {
    final photos = MemoryPhotoStore();
    final a = AppState(photos: photos);
    await t.pump();
    final pic = Uint8List.fromList([1, 2, 3]);
    a.update(() => a.vehicle.photo = pic);
    expect(photos.files[a.vehicle.id], pic);

    // Unrelated changes don't rewrite it.
    final writes = photos.writes;
    a.update(() => a.vehicle.name = 'x');
    expect(photos.writes, writes);
    a.dispose();

    final b = AppState(photos: photos);
    await t.pump();
    expect(b.vehicle.photo, pic);

    // Removing the photo deletes the file.
    b.update(() => b.vehicle.photo = null);
    expect(photos.files, isEmpty);
    b.dispose();
  });

  test('photos are files in the given folder', () async {
    final dir = await Directory.systemTemp.createTemp('photos');
    addTearDown(() => dir.delete(recursive: true));
    final store = FilePhotoStore(dir);
    final pic = Uint8List.fromList([9, 8, 7]);

    await store.save('a/b', pic);
    expect(await store.load('a/b'), pic);
    expect(dir.listSync().single.path, endsWith('a_b.jpg'));

    await store.save('a/b', null);
    expect(await store.load('a/b'), isNull);
  });
}
