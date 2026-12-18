import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/window_events.g.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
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

class _Picker extends FilePickerPlatform {
  final result = Completer<Uri?>();
  int requests = 0;

  @override
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) {
    requests++;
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
        final picker = _Picker();
        final previous = FilePickerPlatform.instance;
        FilePickerPlatform.instance = picker;
        addTearDown(() => FilePickerPlatform.instance = previous);
        var published = false;
        const publish = BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.moodiary_desktop.WindowHost.publishExport',
          WindowHost.pigeonChannelCodec,
        );
        tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(publish, (_) async {
              published = true;
              return [true];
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
                  child: const DesktopSettingsView(
                    request: (path: ExportRoute.path, sequence: 1),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final backup = find.text(l10n.export.backupExport);
        await tester.ensureVisible(backup);
        await tester.pumpAndSettle();
        await tester.tap(backup);
        await tester.pump();
        expect(archive.started, isTrue);
        if (packing) desktopWindow.setLocked(true, fromSleep: true);
        archive.result.complete(source.path);
        await tester.pumpAndSettle();
        expect(picker.requests, packing ? 0 : 1);
        if (!packing) {
          expect(finished, isFalse);
          desktopWindow.setLocked(true);
          picker.result.complete(out.uri);
          await tester.pumpAndSettle();
        }
        expect(finished, isTrue);
        expect(published, isFalse);
        expect(out.listSync(), isEmpty);
      },
    );
  }
}
