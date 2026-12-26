import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_native/moodiary_native.dart';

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
  String? selectedPath;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('media-export-');
    addTearDown(() => dir.deleteSync(recursive: true));
    target = File.fromUri(dir.uri.resolve('Movie.mov'))
      ..writeAsStringSync('original');
    source = _Source();
    selectedPath = target.path;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const panel = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.moodiary_native.FileStagingApi.showSavePanel',
      FileStagingApi.pigeonChannelCodec,
    );
    messenger.setMockDecodedMessageHandler(panel, (msg) async {
      expect(msg, ['Movie.mov']);
      return [selectedPath];
    });
    const mac = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.moodiary_native.FileStagingApi.replacementDirectory',
      FileStagingApi.pigeonChannelCodec,
    );
    messenger.setMockDecodedMessageHandler<Object?>(mac, (msg) async {
      expect(msg, [selectedPath]);
      return [dir.createTempSync().path];
    });
    const publish = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.moodiary_native.FileStagingApi.publishExport',
      FileStagingApi.pigeonChannelCodec,
    );
    messenger.setMockDecodedMessageHandler<Object?>(publish, (msg) async {
      final args = msg! as List<Object?>;
      final stage = File(args.first! as String);
      final destination = File(args.last! as String);
      if (destination.existsSync()) return ['exists'];
      stage.renameSync(destination.path);
      return [null];
    });
    addTearDown(() {
      messenger.setMockDecodedMessageHandler(panel, null);
      messenger.setMockDecodedMessageHandler<Object?>(mac, null);
      messenger.setMockDecodedMessageHandler<Object?>(publish, null);
    });
  });
  test(
    'bulk copies publish only complete files with exclusive names',
    () async {
      final input = File.fromUri(dir.uri.resolve('input'))
        ..writeAsStringSync('complete');
      final results = await Future.wait([
        for (var i = 0; i < 2; i++)
          FileDelivery.save(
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
        await FileDelivery.save(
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
  test('truncation preserves UTF-8, collision suffix and extension', () async {
    final source = File('${dir.path}/input')..writeAsStringSync('content');
    final name = "${'日' * 100}.png";
    for (var i = 0; i < 2; i++) {
      expect(
        await FileDelivery.save(
          source,
          name,
          folder: dir.path,
          canDeliver: () => true,
        ),
        isTrue,
      );
    }
    expect(
      File("${dir.path}/${'日' * 82} (2).png").readAsStringSync(),
      'content',
    );
  });

  test('lock during a save dialog prevents delivery', () async {
    var allowed = true;
    final save = FileDelivery.save(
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
    selectedPath = null;
    expect(
      await FileDelivery.save(source, 'Movie.mov', canDeliver: () => true),
      isFalse,
    );
    expect(source.reads, 0);
    expect(target.readAsStringSync(), 'original');
    expect(dir.listSync(), hasLength(1));
  });
  test('large replacement streams chunks to the selected file', () async {
    expect(
      await FileDelivery.save(source, 'Movie.mov', canDeliver: () => true),
      isTrue,
    );
    expect(source.reads, 512);
    expect(target.lengthSync(), 32 * 1024 * 1024);
    expect(dir.listSync(), hasLength(1));
  });
  test('a partial copy cannot truncate an existing destination', () async {
    source.fail = true;
    await expectLater(
      FileDelivery.save(source, 'Movie.mov', canDeliver: () => true),
      throwsA(isA<FileSystemException>()),
    );
    expect(source.reads, 1);
    expect(target.readAsStringSync(), 'original');
    expect(dir.listSync(), hasLength(1));
  });
  test('failed final replacement cleans up staging without touching the destination', () async {
    selectedPath = dir.path;
    await expectLater(
      FileDelivery.save(source, 'Movie.mov', canDeliver: () => true),
      throwsA(anyOf(isA<FileSystemException>(), isA<PlatformException>())),
    );
    expect(source.reads, 512);
    expect(target.readAsStringSync(), 'original');
    expect(dir.listSync(), hasLength(1));
  });

  group('FileDelivery.sanitizeFileName', () {
    test('strips Windows illegal characters, control chars, and trailing dots or spaces', () {
      expect(
        FileDelivery.sanitizeFileName('a<b>c:d"e|f?g*h\x01\x1f.txt'),
        'a_b_c_d_e_f_g_h__.txt',
      );
      expect(FileDelivery.sanitizeFileName('report.txt...'), 'report.txt');
      expect(FileDelivery.sanitizeFileName('report   '), 'report');
      expect(FileDelivery.sanitizeFileName('notes .pdf '), 'notes.pdf');
      expect(FileDelivery.sanitizeFileName('...'), 'file');
      expect(FileDelivery.sanitizeFileName('   '), 'file');
    });

    test(
      'escapes Windows reserved device names with or without extensions',
      () {
        for (final reserved in const [
          'CON',
          'con',
          'PRN',
          'AUX',
          'NUL',
          'COM1',
          'com9',
          'LPT1',
          'lpt9',
        ]) {
          expect(FileDelivery.sanitizeFileName(reserved), '_$reserved');
          expect(
            FileDelivery.sanitizeFileName('$reserved.pdf'),
            '_$reserved.pdf',
          );
          expect(
            FileDelivery.sanitizeFileName('$reserved.tar.gz'),
            '_$reserved.tar.gz',
          );
          expect(
            FileDelivery.sanitizeFileName('$reserved.pdf', number: 2),
            '_$reserved (2).pdf',
          );
        }
        expect(FileDelivery.sanitizeFileName('COM0.txt'), 'COM0.txt');
        expect(FileDelivery.sanitizeFileName('console.txt'), 'console.txt');
      },
    );

    test('isValidFileName enforces cross-platform and Windows rules', () {
      expect(FileDelivery.isValidFileName('notes.txt'), isTrue);
      expect(FileDelivery.isValidFileName('COM0.txt'), isTrue);
      for (final bad in const [
        '',
        '  ',
        '.',
        '..',
        'a.',
        'a ',
        'a:b',
        'CON',
        'nul.txt',
      ]) {
        expect(FileDelivery.isValidFileName(bad), isFalse, reason: bad);
      }
    });
  });
}
