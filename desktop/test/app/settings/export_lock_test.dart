import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/testing.dart';

class _Archive extends Fake implements IBackupArchive {
  final result = Completer<String>();
  bool started = false;

  @override
  Future<String> export() {
    started = true;
    return result.future;
  }
}

void main() {
  setUpAll(setupPluralResolvers);
  for (final packing in [true, false]) {
    testWidgets(
      'settings backup stops on lock during ${packing ? 'generation' : 'folder selection'}',
      (tester) async {
        KVStore.installForTesting(MemoryKVStorage());
        addTearDown(KVStore.resetForTesting);
        addTearDown(() => desktopWindow.setLocked(false));
        final root = Directory.systemTemp.createTempSync('settings-lock-');
        addTearDown(() => root.deleteSync(recursive: true));
        final source = File.fromUri(root.uri.resolve('backup.zip'))
          ..writeAsStringSync('private');
        final out = root.createTempSync();
        final archive = _Archive();
        final picker = Completer<String?>();
        var requests = 0;
        var published = false;
        const publish = BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.moodiary_native.FileStagingApi.publishExport',
          FileStagingApi.pigeonChannelCodec,
        );
        tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(publish, (_) async {
              published = true;
              return [null];
            });
        var finished = false;
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [backupArchiveProvider.overrideWithValue(archive)],
            child: TranslationProvider(
              child: MuiTestApp(
                density: const MuiDensity.pointer(),
                home: TransferScope(
                  register: (kind, {cancel, progress}) {
                    expect(kind, TransferKind.backup);
                    return () => finished = true;
                  },
                  child: DesktopSettingsView(
                    pickDirectory: () {
                      requests++;
                      return picker.future;
                    },
                    request: (path: ExportRoute.path, sequence: 1),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final backup = find.widgetWithText(MButton, l10n.export.sectionExport);
        await tester.ensureVisible(backup);
        await tester.pumpAndSettle();
        await tester.tap(backup);
        await tester.pump();
        expect(archive.started, isTrue);
        if (packing) desktopWindow.setLocked(true, fromSleep: true);
        archive.result.complete(source.path);
        await tester.pumpAndSettle();
        expect(requests, packing ? 0 : 1);
        if (!packing) {
          expect(finished, isFalse);
          desktopWindow.setLocked(true);
          picker.complete(out.path);
          await tester.pumpAndSettle();
        }
        expect(finished, isTrue);
        expect(published, isFalse);
        expect(out.listSync(), isEmpty);
      },
    );
  }
}
