import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/exit_barrier.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('writes without a window run and propagate errors', (
    tester,
  ) async {
    const key = ValueKey('page');
    await tester.pumpWidget(const SizedBox(key: key));
    final context = tester.element(find.byKey(key));
    var calls = 0;
    expect(
      await WriteScope.run(context, () async {
        calls++;
      }),
      isTrue,
    );
    expect(calls, 1);
    final error = StateError('write failed');
    await expectLater(
      WriteScope.run(context, () async => throw error),
      throwsA(same(error)),
    );
  });

  testWidgets('a failed write reaches both the caller and the pending exit', (
    tester,
  ) async {
    final barrier = ExitBarrier(flush: () async => true, reveal: () {});
    const key = ValueKey('page');
    await tester.pumpWidget(
      ExitInputGuard(
        barrier: barrier,
        child: const SizedBox(key: key),
      ),
    );
    final context = tester.element(find.byKey(key));
    expect(await WriteScope.run(context, () async {}), isTrue);
    final pending = Completer<void>();
    final error = StateError('write failed');
    final failure = expectLater(
      WriteScope.run(context, () => pending.future),
      throwsA(same(error)),
    );
    final quit = barrier.request();
    expect(
      await WriteScope.run(context, () async => fail('late write')),
      isFalse,
    );
    pending.completeError(error);
    await failure;
    expect(await quit, ExitDecision.cancel);
    expect(await WriteScope.run(context, () async {}), isTrue);
  });

  test('ordinary quit waits for protected cloud work', () async {
    var quits = 0;
    final guard = SyncOperationGuard();
    addTearDown(guard.dispose);
    final window = DesktopWindow(hide: () {}, quit: () => quits++)
      ..onFlush = () async => true;
    window.exitBarrier.cloudWriteInProgress = () => guard.isBusy;
    final complete = Completer<void>();
    final work = guard.tryRun(() async {
      await complete.future;
    });
    Future<void> quit() async {
      if (await window.handleTerminateRequest() == AppExitResponse.exit) {
        quits++;
      }
    }

    await quit();
    expect(quits, 0);
    expect(window.exitBarrier.blocked.value, isFalse);
    complete.complete();
    await work;
    await quit();
    expect(quits, 1);
  });
  testWidgets('flush indicator waits 300 ms and leaves on completion', (
    tester,
  ) async {
    final pending = Completer<bool>();
    final barrier = ExitBarrier(flush: () => pending.future, reveal: () {})
      ..navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          density: const MuiDensity.pointer(),
          navigatorKey: barrier.navigatorKey,
          home: const SizedBox.expand(),
        ),
      ),
    );
    final result = barrier.request();
    await tester.pump(const Duration(milliseconds: 299));
    expect(find.text(l10n.desktop.savingChanges), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(find.text(l10n.desktop.savingChanges), findsOneWidget);
    pending.complete(true);
    await tester.pumpAndSettle();
    expect(await result, ExitDecision.saved);
    expect(find.text(l10n.desktop.savingChanges), findsNothing);
  });

  testWidgets('exit task dialogs cover blocking work and cancel safely', (
    tester,
  ) async {
    var saved = true;
    final barrier = ExitBarrier(flush: () async => saved, reveal: () {})
      ..navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          platform: .macOS,
          density: const MuiDensity.pointer(),
          navigatorKey: barrier.navigatorKey,
          navigatorObservers: [
            MBlockingTaskObserver(coversTasks: barrier.coversTasks),
          ],
          home: const SizedBox.expand(),
        ),
      ),
    );
    Future<void> check(String title, String confirm, String cancel) async {
      final decision = barrier.request();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(title), findsOneWidget);
      expect(
        tester.getCenter(find.text(cancel)).dx,
        lessThan(tester.getCenter(find.text(confirm)).dx),
      );
      await tester.tap(find.text(cancel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(await decision, ExitDecision.cancel);
      expect(barrier.blocked.value, isFalse);
    }

    final finish = barrier.register(.backup);
    final task = MBlockingTask.run(
      barrier.navigatorKey!.currentState!.overlay!.context,
      label: 'Packing',
    );
    await tester.pump();
    await check(
      l10n.desktop.exitExport,
      l10n.desktop.cancelQuit,
      l10n.desktop.continueExport,
    );
    expect(find.text('Packing'), findsOneWidget);
    finish();
    final done = task.done();
    await tester.pumpAndSettle();
    await done;
    final received = barrier.register(.receive, progress: () => '1 / 2 MB');
    await check(
      l10n.desktop.exitLan,
      l10n.desktop.interruptQuit,
      l10n.desktop.wait,
    );
    barrier.syncBackend = () => 'WebDAV';
    saved = false;
    await check(
      l10n.desktop.exitTasks,
      l10n.desktop.quitAnyway,
      l10n.desktop.stay,
    );
    saved = true;
    received();
    await check(
      l10n.desktop.exitSync,
      l10n.desktop.stopQuit,
      l10n.desktop.wait,
    );
    expect(await barrier.request(hideOnly: true), ExitDecision.saved);
    barrier.blocked.value = false;
    var stopped = false, cancelled = false;
    barrier.stopSync = () => stopped = true;
    barrier.register(.export, cancel: () => cancelled = true);
    final quit = barrier.request();
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.desktop.quitAnyway));
    await tester.pumpAndSettle();
    expect(await quit, ExitDecision.discard);
    expect(stopped, isTrue);
    expect(cancelled, isTrue);
  });

  testWidgets('protected work explains the refused quit above its indicator', (
    tester,
  ) async {
    var busy = true, reveals = 0;
    final barrier =
        ExitBarrier(flush: () async => true, reveal: () => reveals++)
          ..navigatorKey = GlobalKey<NavigatorState>()
          ..cloudWriteInProgress = () => busy;
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          density: const MuiDensity.pointer(),
          navigatorKey: barrier.navigatorKey,
          navigatorObservers: [
            MBlockingTaskObserver(coversTasks: barrier.coversTasks),
          ],
          home: const SizedBox.expand(),
        ),
      ),
    );
    final task = MBlockingTask.run(
      barrier.navigatorKey!.currentState!.overlay!.context,
      label: 'Converting',
    );
    await tester.pump();
    final quit = barrier.request();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(reveals, 1);
    expect(find.text(l10n.desktop.exitBlocked), findsOneWidget);
    expect(find.text(l10n.desktop.quitAnyway), findsNothing);
    final title = tester.element(find.text(l10n.desktop.exitBlocked));
    await tester.tap(find.text(title.muiL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(await quit, ExitDecision.cancel);
    expect(find.text(l10n.desktop.exitBlocked), findsNothing);
    expect(barrier.blocked.value, isFalse);
    busy = false;
    final done = task.done();
    await tester.pumpAndSettle();
    await done;
    expect(await barrier.request(), ExitDecision.saved);
  });

  testWidgets('failed flush prompts for both close and quit', (tester) async {
    var quits = 0;
    final window = DesktopWindow(hide: () {}, quit: () => quits++)
      ..onFlush = () async => false;
    final key = GlobalKey<NavigatorState>();
    window.exitBarrier.navigatorKey = key;
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          density: const MuiDensity.pointer(),
          navigatorKey: key,
          home: const SizedBox.expand(),
        ),
      ),
    );
    final terminate = window.handleTerminateRequest();
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.common.cancel));
    await tester.pumpAndSettle();
    expect(await terminate, AppExitResponse.cancel);
    expect(quits, 0);
    final close = window.handleMainCloseRequest();
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.desktop.quitAnyway));
    await tester.pumpAndSettle();
    await close;
    expect(quits, 1);
  });

  testWidgets('stalled flush prompts, then Cancel survives a late success', (
    tester,
  ) async {
    final stalled = Completer<bool>();
    var attempts = 0;
    var quits = 0;
    final window = DesktopWindow(hide: () {}, quit: () => quits++);
    final barrier = window.exitBarrier;
    window.onFlush = () =>
        ++attempts == 1 ? stalled.future : Future.value(true);
    barrier.navigatorKey = GlobalKey<NavigatorState>();
    var edits = 0;
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          density: const MuiDensity.pointer(),
          navigatorKey: barrier.navigatorKey,
          builder: (_, child) =>
              ExitInputGuard(barrier: barrier, child: child!),
          home: Center(
            child: MButton(label: 'Edit', onPressed: () => edits++),
          ),
        ),
      ),
    );
    final pending = window.handleMainCloseRequest();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(l10n.desktop.quitAnyway), findsOneWidget);
    await tester.tap(find.text(l10n.common.cancel));
    await tester.pumpAndSettle();
    await pending;
    expect(quits, 0);
    stalled.complete(true);
    await tester.pumpAndSettle();
    expect(quits, 0);
    expect(barrier.blocked.value, isFalse);
    await tester.tap(find.text('Edit'));
    expect(edits, 1);
    expect(await window.handleTerminateRequest(), AppExitResponse.exit);
    expect(attempts, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sessionEnding never blocks input or approves the next close', (
    tester,
  ) async {
    var attempts = 0;
    final session = Completer<bool>();
    var quits = 0;
    final window = DesktopWindow(hide: () {}, quit: () => quits++);
    final barrier = window.exitBarrier;
    window.onFlush = () =>
        ++attempts == 1 ? session.future : Future.value(false);
    final sessionFuture = window.sessionEnding();
    expect(attempts, 1);
    expect(barrier.blocked.value, isFalse);
    session.complete(true);
    await sessionFuture;
    await tester.idle();
    await window.handleMainCloseRequest();
    expect(attempts, 2);
    expect(quits, 0);
    expect(barrier.blocked.value, isFalse);
  });

  test('reset refuses both window close and application terminate until it finishes', () async {
    final reset = Completer<void>();
    var attempts = 0;
    var quits = 0;
    final window = DesktopWindow(hide: () {}, quit: () => quits++);
    final barrier = window.exitBarrier;
    window.onFlush = () async {
      attempts++;
      return true;
    };
    final pending = barrier.runReset(() => reset.future);
    await window.handleMainCloseRequest();
    expect(quits, 0);
    expect(await window.handleTerminateRequest(), AppExitResponse.cancel);
    expect(attempts, 0);
    reset.completeError(StateError('failed reset'));
    await expectLater(pending, throwsStateError);
    expect(await window.handleTerminateRequest(), AppExitResponse.exit);
    expect(attempts, 1);
  });

  test(
    'quit waits once for model disposal after flushing, hide leaves it alone',
    () async {
      final stopped = Completer<void>();
      final started = Completer<void>();
      final events = <String>[];
      final window =
          DesktopWindow(hide: () => events.add('hide'), hideOnClose: () => true)
            ..onFlush = () async {
              events.add('flush');
              return true;
            }
            ..onShutdown = () {
              events.add('shutdown');
              started.complete();
              return stopped.future;
            };
      await window.handleMainCloseRequest();
      expect(events, ['flush', 'hide']);
      final first = window.handleTerminateRequest();
      await started.future;
      final second = window.handleTerminateRequest();
      stopped.complete();
      expect(await first, AppExitResponse.exit);
      expect(await second, AppExitResponse.exit);
      expect(events, ['flush', 'hide', 'flush', 'shutdown']);
    },
  );

  test('main close hides after flush while terminate exits', () async {
    var hides = 0;
    var quits = 0;
    final macWindow = DesktopWindow(
      hide: () => hides++,
      quit: () => quits++,
      hideOnClose: () => true,
    )..onFlush = () async => true;
    await macWindow.handleMainCloseRequest();
    expect(hides, 1);
    expect(quits, 0);
    expect(macWindow.exitBarrier.blocked.value, isFalse);
    expect(await macWindow.handleTerminateRequest(), AppExitResponse.exit);
  });

  testWidgets(
    'Windows quit close behavior checks full exit barrier and shuts down',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.desktopCloseBehavior.set(DesktopCloseBehavior.quit.value);

      final events = <String>[];
      final window =
          DesktopWindow(
              hide: () => events.add('hide'),
              quit: () => events.add('quit'),
              hideOnClose: Platform.isWindows ? null : () => false,
            )
            ..onFlush = () async {
              events.add('flush');
              return true;
            }
            ..onShutdown = () async => events.add('shutdown');
      final removeHook = window.addShutdownHook(
        () => events.add('tray-dispose'),
      );
      addTearDown(removeHook);
      window.exitBarrier.navigatorKey = GlobalKey<NavigatorState>();
      window.exitBarrier.syncBackend = () => 'WebDAV';
      var stopped = false;
      window.exitBarrier.stopSync = () => stopped = true;

      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            platform: TargetPlatform.windows,
            density: const MuiDensity.pointer(),
            navigatorKey: window.exitBarrier.navigatorKey,
            home: const SizedBox.expand(),
          ),
        ),
      );

      final cancelled = window.handleMainCloseRequest();
      await tester.pumpAndSettle();
      expect(find.text(l10n.desktop.exitSync), findsOneWidget);
      await tester.tap(find.text(l10n.desktop.wait));
      await tester.pumpAndSettle();
      await cancelled;
      expect(events, ['flush']);
      expect(stopped, isFalse);

      final confirmed = window.handleMainCloseRequest();
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.stopQuit));
      await tester.pumpAndSettle();
      await confirmed;
      expect(stopped, isTrue);
      expect(events, ['flush', 'flush', 'tray-dispose', 'shutdown', 'quit']);
    },
  );

  test(
    'Windows tray close behavior hides on close and disposes tray on exit',
    () async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.desktopCloseBehavior.set(DesktopCloseBehavior.tray.value);

      final events = <String>[];
      final window =
          DesktopWindow(
              hide: () => events.add('hide'),
              quit: () => events.add('quit'),
              hideOnClose: Platform.isWindows ? null : () => true,
            )
            ..onFlush = () async {
              events.add('flush');
              return true;
            }
            ..onShutdown = () async => events.add('shutdown');
      window.addShutdownHook(() => events.add('tray-dispose'));
      // Active sync does not block hiding to the system tray.
      window.exitBarrier.syncBackend = () => 'WebDAV';

      await window.handleMainCloseRequest();
      expect(events, ['flush', 'hide']);
      expect(window.exitBarrier.blocked.value, isFalse);

      window.exitBarrier.syncBackend = null;
      expect(await window.handleTerminateRequest(), AppExitResponse.exit);
      expect(events, ['flush', 'hide', 'flush', 'tray-dispose', 'shutdown']);
    },
  );

  testWidgets(
    'exit blocks editing, shares the decision and defaults to Cancel',
    (tester) async {
      final save = Completer<bool>();
      var reveals = 0;
      var taps = 0;
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final barrier = ExitBarrier(
        flush: () => save.future,
        reveal: () => reveals++,
      )..navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            density: const MuiDensity.pointer(),
            navigatorKey: barrier.navigatorKey,
            builder: (_, child) =>
                ExitInputGuard(barrier: barrier, child: child!),
            home: Focus(
              focusNode: focus,
              autofocus: true,
              child: Center(
                child: MButton(label: 'Edit', onPressed: () => taps++),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      final result = barrier.request();
      expect(barrier.request(), same(result));
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isFalse);
      await tester.tap(find.text('Edit'), warnIfMissed: false);
      expect(taps, 0);

      save.complete(false);
      await tester.pumpAndSettle();
      expect(reveals, 1);
      expect(find.text(l10n.desktop.quitAnyway), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await result, ExitDecision.cancel);
      await tester.tap(find.text('Edit'));
      expect(taps, 1);

      final discard = barrier.request();
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.quitAnyway));
      await tester.pumpAndSettle();
      expect(await discard, ExitDecision.discard);
      expect(barrier.blocked.value, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
