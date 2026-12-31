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
  setUpAll(() => previousLocale = AppLocaleController.currentLocale);
  tearDownAll(() => AppLocaleController.setLocale(previousLocale));
  setUp(() {
    AppLocaleController.setLocale(AppLocale.en);
    addTearDown(() => AppLocaleController.setLocale(previousLocale));
  });

  Future<void> pumpBackupSync(WidgetTester tester) async {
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
        child: const MuiTestApp(home: MobileBackupSyncPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('concurrency writes only confirmed drafts', (tester) async {
    await pumpBackupSync(tester);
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
      final bounds = tester.getRect(find.byType(MSlider));
      await tester.tapAt(Offset(bounds.right - 2, bounds.center.dy));
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.syncConcurrency.get(), initial);
      await tester.tap(
        find.text(confirm ? l10n.common.save : l10n.common.cancel),
      );
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.syncConcurrency.get(), confirm ? maximum : initial);
    }
  });

  testWidgets('poll interval selects discrete presets and warns under 30s', (
    tester,
  ) async {
    await pumpBackupSync(tester);
    final row = find.text(l10n.sync.pollInterval);
    await tester.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<MCallout>(find.byType(MCallout)).level,
      MCalloutLevel.info,
    );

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
    final longOption = find.text(l10n.sync.minutes(count: 10));
    await tester.ensureVisible(longOption);
    await tester.pumpAndSettle();
    await tester.tap(longOption);
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.syncPollInterval.get(), 600);
    expect(
      tester.widget<MCallout>(find.byType(MCallout)).level,
      MCalloutLevel.info,
    );
  });
}
