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
  Completer<void>? startGate;
  bool granted = true;
  bool stopFails = false;
  final calls = <String>[];
  late File file;

  @override
  Future<bool> hasPermission({bool request = true}) async {
    calls.add('permission:$request');
    return granted;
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
    if (stopFails) throw StateError('stop failed');
    states.add(.stop);
    return file.path;
  }

  @override
  Future<void> cancel() async {
    calls.add('cancel');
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
      'interruptions freeze levels and elapsed until an explicit resume',
      () async {
        await record.start();
        var changes = 0;
        record.addListener(() => changes++);
        device.levels.add(Amplitude(current: -20, max: 0));
        expect(record.sample(0), greaterThan(.5));
        expect(changes, 0);
        device.states.add(.pause);
        expect(record.reason, RecordingPause.interruption);
        final paused = record.elapsed;
        device.levels.add(Amplitude(current: -10, max: 0));
        expect(record.samples.value, 1);
        expect(record.elapsed, paused);
        await record.resume();
        expect(record.phase, RecordingPhase.recording);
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
      'failed stop hands off a nonempty take and never cancels it',
      () async {
        device.stopFails = true;
        await record.start();
        final saved = <RecordingFile>[];
        await record.finish((f) async {
          saved.add(f);
          return true;
        });
        expect(device.file.path, endsWith(saved.single.fileName));
        expect(device.calls, ['permission:true', 'start', 'stop', 'dispose']);
        expect(device.file.existsSync(), isTrue);
      },
    );
    test('a rejected handoff stays stopped for retry', () async {
      await record.start();
      await expectLater(record.finish((_) async => false), throwsStateError);
      expect(record.stopped, isTrue);
      expect(record.canResume, isFalse);
      expect(device.file.existsSync(), isTrue);
      await record.finish((_) async => true);
      expect(record.phase, RecordingPhase.idle);
      expect(device.calls.where((e) => e == 'stop'), hasLength(1));
      expect(device.file.existsSync(), isTrue);
    });

    test('leaving during Undo discards without inserting', () async {
      await record.start();
      final token = (await record.discard())!;
      await record.finish((_) async => fail('discarded take inserted'));
      expect(device.file.existsSync(), isFalse);
      expect(record.undoDiscard(token), isFalse);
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
        expect(device.file.path, endsWith(saved.single.fileName));
        expect(device.calls, ['permission:true', 'start', 'stop', 'dispose']);
        expect(device.file.existsSync(), isTrue);
      },
    );
  });
  testWidgets('denied panel rechecks on return', (tester) async {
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
    final editor = MoodiaryEditorController(recording: record);
    device.granted = false;
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          disableAnimations: true,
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
    expect(find.text(l10n.picker.openSettings), findsOneWidget);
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
  });
}
