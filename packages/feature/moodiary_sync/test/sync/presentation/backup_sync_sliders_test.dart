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
  testWidgets('poll interval and concurrency write only confirmed drafts', (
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
    for (final (title, key, initial, maximum, formatted) in [
      (
        l10n.sync.pollInterval,
        MoodiaryKVs.syncPollInterval,
        30,
        600,
        l10n.sync.minutes(count: 10),
      ),
      (l10n.sync.concurrency, MoodiaryKVs.syncConcurrency, 8, 16, '16'),
    ]) {
      for (final confirm in [false, true]) {
        final row = find.text(title);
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
          find.semantics.byPredicate((node) => node.value == formatted),
          findsOne,
        );
        expect(key.get(), initial);
        await tester.tap(
          find.text(confirm ? l10n.common.ok : l10n.common.cancel),
        );
        await tester.pumpAndSettle();
        expect(key.get(), confirm ? maximum : initial);
      }
    }
  });
}
