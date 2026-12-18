import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/shell/diary_export.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/media_export.dart';
import 'package:moodiary_desktop/app/window/window_events.g.dart';

class _Selector extends FileSelectorPlatform {
  String? path;
  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async {
    expect(options.suggestedName, 'Movie.mov');
    return path == null ? null : FileSaveLocation(path!);
  }
}

class _Source extends Fake implements File {
  int reads = 0;
  bool fail = false;
  void Function()? onChunk;
  @override
  Stream<List<int>> openRead([int? start, int? end]) async* {
    final chunk = Uint8List(64 * 1024);
    for (var i = 0; i < 512; i++) {
      reads++;
      yield chunk;
      onChunk?.call();
      if (fail) throw const FileSystemException('read failed');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late File target;
  late _Source source;
  late _Selector selector;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('media-export-');
    addTearDown(() => dir.deleteSync(recursive: true));
    target = File.fromUri(dir.uri.resolve('Movie.mov'))
      ..writeAsStringSync('original');
    source = _Source();
    final old = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = selector = _Selector()..path = target.path;
    addTearDown(() => FileSelectorPlatform.instance = old);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const mac = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.moodiary_desktop.MacExportHost.replacementDirectory',
      MacExportHost.pigeonChannelCodec,
    );
    messenger.setMockDecodedMessageHandler<Object?>(mac, (msg) async {
      expect(msg, [selector.path]);
      return [dir.createTempSync().path];
    });
    const publish = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.moodiary_desktop.WindowHost.publishExport',
      WindowHost.pigeonChannelCodec,
    );
    messenger.setMockDecodedMessageHandler<Object?>(publish, (msg) async {
      final args = msg! as List<Object?>;
      final stage = File(args.first! as String);
      final destination = File(args.last! as String);
      if (destination.existsSync()) return [false];
      stage.renameSync(destination.path);
      return [true];
    });
    addTearDown(
      () => messenger.setMockDecodedMessageHandler<Object?>(publish, null),
    );
    const win = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.moodiary_desktop.WindowsExportHost.commitExport',
      WindowsExportHost.pigeonChannelCodec,
    );
    messenger.setMockDecodedMessageHandler<Object?>(win, (msg) async {
      final args = msg! as List<Object?>;
      try {
        await File(args.first! as String).rename(args.last! as String);
        return [null];
      } on FileSystemException {
        return ['replace', 'failed', null];
      }
    });
    addTearDown(() {
      messenger.setMockDecodedMessageHandler<Object?>(mac, null);
      messenger.setMockDecodedMessageHandler<Object?>(win, null);
    });
  });
  test(
    'bulk copies publish only complete files with exclusive names',
    () async {
      final input = File.fromUri(dir.uri.resolve('input'))
        ..writeAsStringSync('complete');
      final results = await Future.wait([
        for (var i = 0; i < 2; i++)
          saveDesktopMedia(
            input,
            '../Movie.mov',
            folder: dir.path,
            canDeliver: () => true,
          ),
      ]);
      expect(results, [true, true]);
      expect(target.readAsStringSync(), 'original');
      for (final n in [2, 3]) {
        expect(
          File('${dir.path}/Movie ($n).mov').readAsStringSync(),
          'complete',
        );
      }
      expect(dir.listSync(), hasLength(4));
    },
  );
  test(
    'interrupted folder copy never exposes an incomplete final file',
    () async {
      var allowed = true;
      source.onChunk = () {
        expect(dir.listSync().whereType<File>().map((file) => file.path), [
          target.path,
        ]);
        allowed = false;
      };
      expect(
        await saveDesktopMedia(
          source,
          'private.mov',
          folder: dir.path,
          canDeliver: () => allowed,
        ),
        isFalse,
      );
      expect(dir.listSync(), hasLength(1));
    },
  );
  test('diary export aborts staging on sleep lock', () async {
    addTearDown(() => desktopWindow.setLocked(false));
    source.onChunk = () => desktopWindow.setLocked(true, fromSleep: true);
    expect(await saveDiaryExport(source, 'Movie.mov'), isFalse);
    expect(source.reads, lessThan(512));
    expect(target.readAsStringSync(), 'original');
    expect(dir.listSync(), hasLength(1));
  });

  test(
    'diary replacement preserves the old file after a partial write',
    () async {
      source.fail = true;
      await expectLater(
        saveDiaryExport(source, 'Movie.mov'),
        throwsA(isA<FileSystemException>()),
      );
      expect(source.reads, 1);
      expect(target.readAsStringSync(), 'original');
      expect(dir.listSync(), hasLength(1));
    },
  );

  test('lock during a save dialog prevents delivery', () async {
    var allowed = true;
    final save = saveDesktopMedia(
      source,
      'Movie.mov',
      canDeliver: () => allowed,
    );
    allowed = false;
    expect(await save, isFalse);
    expect(source.reads, 0);
    expect(target.readAsStringSync(), 'original');
  });
  test('canceling the save panel never opens the attachment', () async {
    selector.path = null;
    expect(
      await saveDesktopMedia(source, 'Movie.mov', canDeliver: () => true),
      isFalse,
    );
    expect(source.reads, 0);
    expect(target.readAsStringSync(), 'original');
    expect(dir.listSync(), hasLength(1));
  });
  test('large replacement streams chunks to the selected file', () async {
    expect(
      await saveDesktopMedia(source, 'Movie.mov', canDeliver: () => true),
      isTrue,
    );
    expect(source.reads, 512);
    expect(target.lengthSync(), 32 * 1024 * 1024);
    expect(dir.listSync(), hasLength(1));
  });
  test('a partial copy cannot truncate an existing destination', () async {
    source.fail = true;
    await expectLater(
      saveDesktopMedia(source, 'Movie.mov', canDeliver: () => true),
      throwsA(isA<FileSystemException>()),
    );
    expect(source.reads, 1);
    expect(target.readAsStringSync(), 'original');
    expect(dir.listSync(), hasLength(1));
  });
  test('failed final replacement cleans up staging without touching the destination', () async {
    selector.path = dir.path;
    await expectLater(
      saveDesktopMedia(source, 'Movie.mov', canDeliver: () => true),
      throwsA(anyOf(isA<FileSystemException>(), isA<PlatformException>())),
    );
    expect(source.reads, 512);
    expect(target.readAsStringSync(), 'original');
    expect(dir.listSync(), hasLength(1));
  });
}
