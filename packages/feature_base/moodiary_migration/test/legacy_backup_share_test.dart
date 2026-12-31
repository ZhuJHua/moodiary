import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show BasicMessageChannel, MethodChannel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _PausedArchive extends Fake implements File {
  final started = Completer<void>();
  final resume = Completer<void>();

  @override
  Stream<List<int>> openRead([int? start, int? end]) async* {
    yield [1];
    started.complete();
    await resume.future;
    yield [2];
  }
}

class _Exporter implements LegacyDataExporter {
  const _Exporter(this.archive);

  final File archive;

  @override
  Future<LegacyExportSummary> inspect() async =>
      (databaseBytes: 1, mediaCount: 0, mediaBytes: 0);

  @override
  Future<String> export({
    required void Function(int, int) onProgress,
    required bool Function() isCancelled,
  }) async => archive.path;
}

void main() {
  late File archive;
  setUpAll(() {
    final root = Directory.systemTemp.createTempSync('legacy-backup-share-');
    addTearDown(() => root.deleteSync(recursive: true));
    PlatformService.get().applicationSupportPath = root.path;
    File('${root.path}/database/default.isar')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1]);
    archive = File('${root.path}/backup.zip')..writeAsBytesSync([1]);
  });

  Finder buttons(MButtonVariant variant, [String? label]) =>
      find.byWidgetPredicate(
        (widget) =>
            widget is MButton &&
            widget.variant == variant &&
            (label == null || widget.label == label),
      );

  TransferCancel? cancelTransfer;
  Future<void> generateArchive(
    WidgetTester tester, {
    bool desktop = false,
  }) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    expect(
      await tester.runAsync(LegacyDatabaseGuard.probe),
      LegacyDatabaseState.pending,
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          legacyDataExporterProvider.overrideWithValue(_Exporter(archive)),
        ],
        child: MuiTestApp(
          home: TransferScope(
            register: (kind, {cancel, progress}) {
              expect(kind, TransferKind.backup);
              cancelTransfer = cancel;
              return () => cancelTransfer = null;
            },
            child: desktop
                ? DesktopMigrationPage(resumeStartup: () async {})
                : MobileMigrationPage(resumeStartup: () async {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final generate = tester.widget<MButton>(
      buttons(.filled, l10n.migration.legacyExport),
    );
    await tester.runAsync(generate.onPressed! as Future<void> Function());
    await tester.pumpAndSettle();
  }

  testWidgets('macOS requires a completed backup save before confirmation', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final output = File('${archive.parent.path}/saved.zip');
    BasicMessageChannel<Object?> channel(String method) =>
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.moodiary_native.FileStagingApi.$method',
          FileStagingApi.pigeonChannelCodec,
        );
    String? destination;
    messenger.setMockDecodedMessageHandler(
      channel('showSavePanel'),
      (_) async => [destination],
    );
    messenger.setMockDecodedMessageHandler(
      channel('replacementDirectory'),
      (_) async => [archive.parent.createTempSync().path],
    );
    // Legacy detection is Android-only. Exercise the macOS delivery of the generated archive.
    await generateArchive(tester, desktop: true);
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final share = buttons(.filled, l10n.migration.legacyShare);
    final confirmation = buttons(.filled, l10n.migration.legacyShareConfirmed);
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(confirmation, findsNothing);
    destination = output.path;
    await tester.runAsync(
      tester.widget<MButton>(share).onPressed! as Future<void> Function(),
    );
    await tester.pumpAndSettle();
    expect(output.readAsBytesSync(), archive.readAsBytesSync());
    expect(confirmation, findsOneWidget);
  });

  testWidgets(
    'macOS quit cancellation waits for staging cleanup and prevents delivery',
    (tester) async {
      final output = File('${archive.parent.path}/cancelled.zip');
      final staging = archive.parent.createTempSync();
      final messenger = tester.binding.defaultBinaryMessenger;
      for (final method in ['showSavePanel', 'replacementDirectory']) {
        messenger.setMockDecodedMessageHandler(
          BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.moodiary_native.FileStagingApi.$method',
            FileStagingApi.pigeonChannelCodec,
          ),
          (_) async => [method == 'showSavePanel' ? output.path : staging.path],
        );
      }
      await generateArchive(tester, desktop: true);
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final share = tester.widget<MButton>(
        buttons(.filled, l10n.migration.legacyShare),
      );
      await tester.runAsync(() async {
        final source = _PausedArchive();
        final payload = File.fromUri(staging.uri.resolve('payload'));
        final saving = IOOverrides.runZoned(
          share.onPressed! as Future<void> Function(),
          createFile: (path) => path == archive.path ? source : payload,
        );
        await source.started.future.timeout(const Duration(seconds: 5));
        expect(payload.lengthSync(), 1);
        var done = false;
        final quit = Future<void>.sync(cancelTransfer!)
            .whenComplete(() => done = true);
        await Future<void>.delayed(Duration.zero);
        expect(done, isFalse);
        source.resume.complete();
        await Future.wait([saving, quit]);
      });
      await tester.pumpAndSettle();
      expect(cancelTransfer, isNull);
      expect(output.existsSync(), isFalse);
      expect(staging.existsSync(), isFalse);
      expect(
        buttons(.filled, l10n.migration.legacyShareConfirmed),
        findsNothing,
      );
    },
  );

  for (final result in [
    'files',
    '',
    'dev.fluttercommunity.plus/share/unavailable',
  ]) {
    testWidgets('requires manual confirmation after share result "$result"', (
      tester,
    ) async {
      final shareResult = Completer<String>();
      final messenger = tester.binding.defaultBinaryMessenger;
      const channel = MethodChannel('dev.fluttercommunity.plus/share');
      messenger.setMockMethodCallHandler(channel, (call) {
        expect(call.method, 'share');
        expect(call.arguments['paths'], [archive.path]);
        expect(call.arguments['mimeTypes'], ['application/zip']);
        return shareResult.future;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await generateArchive(tester);
      final share = buttons(.filled, l10n.migration.legacyShare);
      final confirmation = buttons(
        .filled,
        l10n.migration.legacyShareConfirmed,
      );
      expect(buttons(.filled), findsOneWidget);
      expect(buttons(.outlined, l10n.migration.legacyAbandon), findsOneWidget);
      expect(buttons(.outlined), findsOneWidget);
      expect(confirmation, findsNothing);
      await tester.tap(share);
      await tester.pump();
      expect(confirmation, findsNothing);
      shareResult.complete(result);
      await tester.pumpAndSettle();
      expect(find.text(l10n.migration.legacyGenerated), findsOneWidget);
      if (result.isEmpty) {
        expect(confirmation, findsNothing);
        return;
      }
      expect(confirmation, findsOneWidget);
      expect(buttons(.outlined, l10n.migration.legacyShare), findsOneWidget);
      await tester.ensureVisible(confirmation);
      await tester.tap(confirmation);
      await tester.pumpAndSettle();
      expect(find.text(l10n.migration.legacySaved), findsOneWidget);
      expect(
        find.text(l10n.migration.legacySharedVerified(name: 'backup.zip')),
        findsOneWidget,
      );
    });
  }
}
