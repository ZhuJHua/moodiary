import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

import '../sync_test_harness.dart';

void main() {
  late AppLocale previousLocale;
  setUpAll(() {
    previousLocale = LocaleSettings.currentLocale;
  });
  tearDownAll(() => LocaleSettings.setLocale(previousLocale));
  setUp(() => LocaleSettings.setLocale(AppLocale.en));
  testWidgets('concurrency writes only confirmed drafts', (tester) async {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
    MoodiaryKVs.autoSync.set(true);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          activeSyncBackendProvider.overrideWithValue(FakeRemoteBackend()),
        ],
        child: TranslationProvider(
          child: const MuiTestApp(home: BackupSyncPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    const initial = 8;
    const maximum = 16;
    for (final confirm in [false, true]) {
      final row = find.text(l10n.sync.concurrency);
      await tester.scrollUntilVisible(
        row,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      final slider = find.byType(MSlider);
      final bounds = tester.getRect(slider);
      await tester.tapAt(Offset(bounds.right - 2, bounds.center.dy));
      await tester.pumpAndSettle();
      expect(
        find.semantics.byPredicate((node) => node.value == '16'),
        findsOne,
      );
      expect(MoodiaryKVs.syncConcurrency.get(), initial);
      await tester.tap(
        find.text(confirm ? l10n.common.ok : l10n.common.cancel),
      );
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.syncConcurrency.get(), confirm ? maximum : initial);
    }
  });

  testWidgets('poll interval selects discrete presets and warns under 30s', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
    MoodiaryKVs.autoSync.set(true);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          activeSyncBackendProvider.overrideWithValue(FakeRemoteBackend()),
        ],
        child: TranslationProvider(
          child: const MuiTestApp(home: BackupSyncPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final row = find.text(l10n.sync.pollInterval);
    await tester.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // Full wrapping poll-interval note is visible before selecting a preset.
    expect(find.text(l10n.sync.pollIntervalNote), findsOneWidget);
    expect(
      tester.widget<MCallout>(find.byType(MCallout)).level,
      MCalloutLevel.info,
    );

    await tester.tap(row);
    await tester.pumpAndSettle();
    // Dismiss without choosing keeps the initial value.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.syncPollInterval.get(), 30);

    // Choosing a <30s preset escalates the callout to warning.
    await tester.tap(row);
    await tester.pumpAndSettle();
    final shortOption = find.text(l10n.sync.seconds(count: 10));
    await tester.ensureVisible(shortOption);
    await tester.pumpAndSettle();
    await tester.tap(shortOption);
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.syncPollInterval.get(), 10);
    expect(
      tester.widget<MCallout>(find.byType(MCallout)).level,
      MCalloutLevel.warning,
    );

    await tester.tap(row);
    await tester.pumpAndSettle();
    final option = find.text(l10n.sync.minutes(count: 10));
    await tester.ensureVisible(option);
    await tester.pumpAndSettle();
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.syncPollInterval.get(), 600);
    expect(
      tester.widget<MCallout>(find.byType(MCallout)).level,
      MCalloutLevel.info,
    );
  });
}
