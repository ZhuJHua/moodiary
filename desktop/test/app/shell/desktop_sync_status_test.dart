import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/shell/desktop_workspace.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  setUpAll(setupPluralResolvers);
  testWidgets(
    'keyboard popover shows diary counts and never attributes global history to the selected backend',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.lastSyncTime.set(DateTime.now().millisecondsSinceEpoch);
      MoodiaryKVs.autoSync.set(false);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            syncBackendReadyProvider.overrideWith((_) async => true),
            syncNetworkConnectedProvider.overrideWith(
              (_) => Stream.value(true),
            ),
          ],
          child: TranslationProvider(
            child: MuiTestApp(
              density: const MuiDensity.pointer(),
              home: Align(
                alignment: .topRight,
                child: DesktopSyncStatusButton(onSettings: (_) {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final trigger = find.byType(MWindowBarStatusButton);
      final container = ProviderScope.containerOf(
        tester.element(trigger),
        listen: false,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      final dirty = container.read(syncDirtyDiaryIdsProvider.notifier);
      dirty.markDirty('one');
      await tester.pumpAndSettle();
      expect(find.text(l10n.sync.pendingLocal(count: 1)), findsOneWidget);
      dirty.clear();
      container.read(activeSyncProviderTypeProvider.notifier).select(.s3);
      await tester.pumpAndSettle();
      expect(find.text(SyncProviderType.s3.label), findsOneWidget);
      expect(find.text(l10n.sync.pendingLocal(count: 1)), findsNothing);
      expect(find.text(l10n.sync.statusSynced), findsNothing);
      expect(find.textContaining(l10n.sync.lastSync(time: '')), findsOneWidget);
      expect(
        tester.widget<MWindowBarStatusButton>(trigger).tone,
        MWindowBarStatusTone.neutral,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(MPopover), findsNothing);
    },
  );

  testWidgets(
    'window bar sync status lights up warning tone for non-ready cloud encryption states',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      String? openedPath;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            syncBackendReadyProvider.overrideWith((_) async => true),
            syncNetworkConnectedProvider.overrideWith(
              (_) => Stream.value(true),
            ),
            cloudStatusProvider.overrideWithBuild(
              (_, _) => const CloudState(.downgrade, null, null, null),
            ),
            hasLocalDekProvider.overrideWith((_) async => true),
          ],
          child: TranslationProvider(
            child: MuiTestApp(
              density: const MuiDensity.pointer(),
              home: Align(
                alignment: .topRight,
                child: DesktopSyncStatusButton(
                  onSettings: (path) => openedPath = path,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final trigger = find.byType(MWindowBarStatusButton);
      expect(
        tester.widget<MWindowBarStatusButton>(trigger).tone,
        MWindowBarStatusTone.warning,
      );
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(find.text(l10n.sync.keyRemoteDecryptedTitle), findsOneWidget);
      await tester.tap(find.text(l10n.desktop.syncEncryptionSettings));
      await tester.pumpAndSettle();
      expect(openedPath, BackupSyncRoute.path);
    },
  );
}
