import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_editor/src/toolbar/editor_toolbar_host.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
import 'package:record/record.dart';

class _Recorder extends Fake implements AudioRecorder {
  final states = StreamController<RecordState>.broadcast(sync: true);
  final levels = StreamController<Amplitude>.broadcast(sync: true);
  final started = Completer<void>();
  final stopping = Completer<void>();
  Completer<void>? startGate, stopGate;
  Completer<bool>? permission;
  bool granted = true;
  bool stopFails = false;
  bool cancelFails = false;
  final calls = <String>[];
  late File file;

  @override
  Future<bool> hasPermission({bool request = true}) async {
    calls.add('permission:$request');
    return permission == null ? granted : await permission!.future;
  }

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    calls.add('start');
    file = File(path)..writeAsBytesSync([1, 2, 3]);
    started.complete();
    await startGate?.future;
  }

  @override
  Stream<RecordState> onStateChanged() => states.stream;

  @override
  Stream<Amplitude> onAmplitudeChanged(Duration interval) => levels.stream;

  @override
  Future<void> pause() async {
    calls.add('pause');
    states.add(.pause);
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
    states.add(.record);
  }

  @override
  Future<String?> stop() async {
    calls.add('stop');
    stopping.complete();
    await stopGate?.future;
    if (stopFails) throw StateError('stop failed');
    states.add(.stop);
    return file.path;
  }

  @override
  Future<void> cancel() async {
    calls.add('cancel');
    if (cancelFails) throw StateError('cancel failed');
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    await levels.close();
    await states.close();
  }
}

void main() {
  group('RecordingController', () {
    late Directory root;
    late _Recorder device;
    late RecordingController record;

    setUp(() {
      root = Directory.systemTemp.createTempSync('editor-recording-');
      device = _Recorder();
      record = RecordingController(
        createRecorder: () => device,
        filePath: (name) => '${root.path}/$name',
      );
    });

    tearDown(() async {
      record.dispose();
      await record.settled;
      root.deleteSync(recursive: true);
    });

    test(
      'double start requests permission once and denied can recheck silently',
      () async {
        device.granted = false;
        await Future.wait([record.start(), record.start()]);
        expect(record.phase, RecordingPhase.denied);
        expect(device.calls, ['permission:true', 'dispose']);
        device = _Recorder();
        await record.start(request: false);
        expect(device.calls, ['permission:false', 'start']);
        expect(record.phase, RecordingPhase.recording);
      },
    );

    test(
      'speech levels stay distinct regardless of silence and peaks',
      () async {
        await record.start();
        double sample(double db) {
          device.levels.add(Amplitude(current: db, max: 0));
          return record.sample(0);
        }

        final speech = sample(-30);
        expect(speech, inExclusiveRange(.4, .5));
        expect(sample(-160), 0);
        expect(sample(-55), 0);
        expect(sample(-45), 0);
        expect(sample(-39), inExclusiveRange(0, .1));
        expect(sample(-33), lessThan(.15));
        expect(sample(-17), closeTo(.8, .01));
        expect(sample(-30), speech);
        expect(sample(-20), inExclusiveRange(.65, .75));
        expect(sample(-5), 1);
        expect(sample(0), 1);
        expect(sample(-30), speech);
        expect(sample(double.nan), 0);
      },
    );

    test(
      'interruptions freeze levels and elapsed until an explicit resume',
      () async {
        await record.start();
        var changes = 0;
        record.addListener(() => changes++);
        for (var i = 0; i < 1000; i++) {
          device.levels.add(Amplitude(current: -50, max: 0));
        }
        expect(record.sampleCount, 256);
        expect(changes, 0);
        expect(record.elapsed, lessThan(const Duration(seconds: 2)));
        device.states.add(.pause);
        expect(record.reason, RecordingPause.interruption);
        final paused = record.elapsed;
        device.levels.add(Amplitude(current: -10, max: 0));
        expect(record.samples.value, 1000);
        expect(record.elapsed, paused);
        await Future.wait([record.resume(), record.resume()]);
        expect(device.calls.where((call) => call == 'resume'), hasLength(1));
        await record.pause(.capture);
        await record.pause(.background);
        expect(record.reason, RecordingPause.capture);
        await record.resume();
        await record.pause(.background);
        expect(record.reason, RecordingPause.background);
      },
    );

    test(
      'discard holds the file, Undo restores paused, stale dismiss is harmless',
      () async {
        await record.start();
        final undo = (await record.discard())!;
        expect(record.active, isFalse);
        expect(device.file.existsSync(), isTrue);
        expect(device.calls.last, 'pause');
        expect(record.undoDiscard(undo), isTrue);
        expect(record.canResume, isTrue);
        await record.resume();
        final next = (await record.discard())!;
        await record.commitDiscard(undo);
        expect(device.file.existsSync(), isTrue);
        await record.commitDiscard(next);
        expect(record.undoDiscard(next), isFalse);
        expect(device.calls, containsAllInOrder(['cancel', 'dispose']));
        expect(device.file.existsSync(), isFalse);
      },
    );

    test(
      'a failed native cancel still releases the recorder and file',
      () async {
        device.cancelFails = true;
        await record.start();
        await record.cancel();
        expect(record.phase, RecordingPhase.idle);
        expect(device.file.existsSync(), isFalse);
        expect(device.calls.last, 'dispose');
      },
    );

    test(
      'failed stop hands off a nonempty take and never cancels it',
      () async {
        device.stopFails = true;
        await record.start();
        final saved = <RecordingFile>[];
        await record.finish((f) async {
          saved.add(f);
          return true;
        });
        expect(saved.single.path, device.file.path);
        expect(device.calls, ['permission:true', 'start', 'stop', 'dispose']);
        expect(device.file.existsSync(), isTrue);
      },
    );
    for (final throws in [true, false]) {
      test(
        'a rejected handoff stays stopped for retry or discard (throws=$throws)',
        () async {
          await record.start();
          await expectLater(
            record.finish((_) async {
              if (throws) throw StateError('insert failed');
              return false;
            }),
            throwsStateError,
          );
          expect(record.stopped, isTrue);
          expect(record.canResume, isFalse);
          expect(device.file.existsSync(), isTrue);
          if (throws) {
            await record.finish((f) async => f.path == device.file.path);
          } else {
            await record.commitDiscard((await record.discard())!);
          }
          expect(record.phase, RecordingPhase.idle);
          expect(device.calls.where((e) => e == 'stop'), hasLength(1));
          expect(device.file.existsSync(), throws);
        },
      );
    }
    test('elapsed advances even with no amplitude callbacks', () async {
      await record.start();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(record.elapsed, greaterThan(Duration.zero));
      expect(record.sampleCount, 0);
    });

    test('leaving during Undo discards without inserting', () async {
      await record.start();
      final token = (await record.discard())!;
      await record.finish((_) async => fail('discarded take inserted'));
      expect(device.file.existsSync(), isFalse);
      expect(record.undoDiscard(token), isFalse);
    });

    test('a platform stop retains the take without a second stop', () async {
      await record.start();
      device.states.add(.stop);
      expect(record.phase, RecordingPhase.paused);
      expect(record.canResume, isFalse);
      await record.resume();
      await record.finish((file) async => file.path == device.file.path);
      expect(device.calls, ['permission:true', 'start', 'dispose']);
      expect(device.file.existsSync(), isTrue);
    });

    test(
      'leave waits for native start, and concurrent finishes insert once',
      () async {
        device.startGate = Completer<void>();
        final start = record.start();
        await device.started.future;
        final saved = <RecordingFile>[];
        Future<bool> insert(RecordingFile file) async {
          saved.add(file);
          return true;
        }

        final first = record.finish(insert);
        final second = record.finish(insert);
        device.startGate!.complete();
        await Future.wait([start, first, second]);
        expect(saved.single.path, device.file.path);
        expect(device.calls, ['permission:true', 'start', 'stop', 'dispose']);
        expect(device.file.existsSync(), isTrue);
      },
    );

    test(
      'leaving before permission resolves cannot start a late capture',
      () async {
        device.permission = Completer<bool>();
        final start = record.start();
        await Future<void>.delayed(Duration.zero);
        final finish = record.finish((_) async => fail('late capture'));
        device.permission!.complete(true);
        await Future.wait([start, finish]);
        expect(device.calls, ['permission:true', 'dispose']);
      },
    );

    test(
      'dispose during start cancels and deletes after start returns',
      () async {
        device.startGate = Completer<void>();
        final start = record.start();
        await device.started.future;
        record.dispose();
        device.startGate!.complete();
        await start;
        await record.settled;
        expect(device.calls, ['permission:true', 'start', 'cancel', 'dispose']);
        expect(device.file.existsSync(), isFalse);
      },
    );

    test('dispose during stop preserves an unclaimed take without cancelling a stopped recorder', () async {
      await record.start();
      device.stopGate = Completer<void>();
      final finish = record.finish(
        (_) async => fail('insertion after dispose'),
      );
      await device.stopping.future;
      record.dispose();
      device.stopGate!.complete();
      await finish;
      expect(device.calls, ['permission:true', 'start', 'stop', 'dispose']);
      expect(device.file.existsSync(), isTrue);
    });
  });
  testWidgets('denied panel rechecks on return, and large controls fit at 320', (
    tester,
  ) async {
    final root = Directory.systemTemp.createTempSync('editor-recording-');
    addTearDown(() => root.deleteSync(recursive: true));
    var device = _Recorder();
    final record = RecordingController(
      createRecorder: () => device,
      filePath: (name) => '${root.path}/$name',
    );
    const channel = MethodChannel(
      'dev.flutter.pigeon.moodiary_native.KeyboardHeightEvents.keyboardHeight',
    );
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final editor = MoodiaryEditorController(recording: record);
    device.granted = false;
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          textScaler: const TextScaler.linear(2),
          disableAnimations: true,
          brightness: .dark,
          home: MScaffold(
            body: EditorToolbarHost(
              controller: editor,
              editable: true,
              onInsertMedia: (_) async {},
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    (editor.focusTarget as ValueNotifier<EditorFocusTarget>).value = .editor;
    await tester.pumpAndSettle();
    editor.insertItem!(InsertItem.record);
    await tester.pumpAndSettle();
    expect(record.phase, RecordingPhase.denied);
    expect(editor.panel.panel, EditorPanel.record);
    expect(find.text(l10n.editor.recording.settings), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.arrowLeft));
    await tester.pumpAndSettle();
    expect(editor.panel.panel, EditorPanel.insert);
    device = _Recorder()..granted = false;
    await tester.tap(find.text(l10n.editor.toolbar.record));
    await tester.pumpAndSettle();
    expect(record.phase, RecordingPhase.denied);
    device = _Recorder();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(device.calls, ['permission:false', 'start']);
    expect(record.phase, RecordingPhase.recording);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(record.reason, RecordingPause.background);
    expect(find.text(l10n.editor.recording.background), findsOneWidget);
    await tester.ensureVisible(find.text(l10n.editor.recording.resume));
    await tester.tap(find.text(l10n.editor.recording.resume));
    await tester.pumpAndSettle();
    expect(record.phase, RecordingPhase.recording);
    await tester.pumpWidget(const SizedBox.shrink());
    record.dispose();
    for (var i = 0; i < 20 && device.file.existsSync(); i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
    }
    expect(device.file.existsSync(), isFalse);
    expect(device.calls.last, 'dispose');
  });
}
