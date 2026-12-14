import 'dart:io';

import 'package:fast_image/fast_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  setUp(() async {
    root = Directory.systemTemp.createTempSync('media-import-');
    PlatformService.resetForTesting();
    addTearDown(() {
      PlatformService.resetForTesting();
      root.deleteSync(recursive: true);
    });
    PlatformService.get().applicationSupportPath = p.join(root.path, 'support');
    await AppFiles.initCreateDir();
    // Keep native derivative generation outside these file ownership tests.
    FastImageRuntime.configure(
      imageDir: root.path,
      thumbDir: AppFiles.imageThumbDir,
    );
  });

  test('HEIF conversion errors are reported to the desktop caller', () async {
    var failures = 0;
    final decoder = PlatformHeifDecoder(onFailure: () => failures++);
    await expectLater(
      decoder.convert(
        p.join(root.path, 'missing.heic'),
        outputPath: p.join(root.path, 'out.jpg'),
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(failures, 1);
  });

  for (final collision in [false, true]) {
    test(
      'imports external image-holiday.jpg (collision: $collision)',
      () async {
        const name = 'image-holiday.jpg';
        final external = File(p.join(root.path, name))
          ..writeAsStringSync('new');
        final managed = File(AppFiles.getRealPath('image', name));
        if (collision) managed.writeAsStringSync('old');

        final saved = await MediaManager.saveImage(XFile(external.path));
        expect(saved, isNotNull);
        expect(saved, isNot(name));
        final copy = File(AppFiles.getRealPath('image', saved!));
        expect(copy.readAsStringSync(), 'new');
        expect(await MediaManager.saveImage(XFile(copy.path)), saved);
        if (collision) expect(managed.readAsStringSync(), 'old');
      },
    );
  }

  test('a managed symlink to external media cannot be reused', () async {
    const name = 'image-link.jpg';
    final external = File(p.join(root.path, name))..writeAsStringSync('linked');
    final link = Link(AppFiles.getRealPath('image', name))
      ..createSync(external.path);
    final saved = await MediaManager.saveImage(XFile(link.path));
    expect(saved, isNotNull);
    expect(saved, isNot(name));
    expect(
      File(AppFiles.getRealPath('image', saved!)).readAsStringSync(),
      'linked',
    );
  }, skip: Platform.isWindows);

  test('imports external video and reuses only the managed copy', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('fc_native_video_thumbnail'),
          (_) async => true,
        );
    const name = 'video-trip.mp4';
    final external = File(p.join(root.path, name))..writeAsStringSync('video');
    final saved = await MediaManager.saveVideo(
      videoFileList: [XFile(external.path)],
    );
    final copyName = saved[external.path]!;
    expect(copyName, isNot(name));
    final copy = File(AppFiles.getRealPath('video', copyName));
    expect(copy.readAsStringSync(), 'video');
    expect(await MediaManager.saveVideo(videoFileList: [XFile(copy.path)]), {
      copy.path: copyName,
    });
  });
}
