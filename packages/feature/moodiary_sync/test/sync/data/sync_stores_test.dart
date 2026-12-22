import 'dart:typed_data';

import 'package:file/memory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_sync/src/data/media_refs.dart';
import 'package:moodiary_sync/src/data/sync_stores.dart';
import 'package:path/path.dart' as p;

import '../sync_test_harness.dart';

void main() {
  late MemoryFileSystem fs;
  late DiskSyncMediaFiles media;
  const baseDir = '/support';

  setUp(() {
    fs = MemoryFileSystem();
    media = DiskSyncMediaFiles(fileSystem: fs, baseDir: baseDir);
  });

  Uint8List bytes(List<int> b) => .fromList(b);

  test(
    'write creates parent dirs and read round-trips at <base>/<type>/<name>',
    () async {
      expect(await media.exists('image', 'a.jpg'), isFalse);
      await media.write('image', 'a.jpg', bytes([1, 2, 3]));

      expect(await media.exists('image', 'a.jpg'), isTrue);
      expect(await media.read('image', 'a.jpg'), bytes([1, 2, 3]));
      expect(fs.file(p.join(baseDir, 'image', 'a.jpg')).existsSync(), isTrue);
    },
  );

  test('collectDiaryMediaEntries 覆盖四类，附件落在 file 目录', () {
    const video = 'video-0123456789012345678901234567890123.mp4';
    final entries = collectDiaryMediaEntries(
      buildDiary(
        id: 'd',
        images: ['image-a.jpg'],
        audios: ['audio-a.m4a'],
        videos: [video],
        files: ['file-a.pdf'],
      ),
    );
    expect(entries, [
      ('image', 'image-a.jpg'),
      ('audio', 'audio-a.m4a'),
      ('video', video),
      ('video', 'thumbnail-0123456789012345678901234567890123.jpeg'),
      ('file', 'file-a.pdf'),
    ]);
  });
}
