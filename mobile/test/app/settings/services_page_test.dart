import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_ml/moodiary_ml.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Models extends Fake implements EmbeddingModelManager {
  @override
  EmbeddingModelSpec get active => embeddingModelCatalog.first;

  @override
  bool isDownloaded(EmbeddingModelSpec spec) => spec == active;
}

void main() {
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
    MoodiaryKVs.assistantEnabled.set(false);
  });

  Future<void> pumpServices(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [embeddingModelManagerProvider.overrideWithValue(_Models())],
        child: TranslationProvider(
          child: const MuiTestApp(home: MobileServicesPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'model download endpoint supports editing custom URL and resetting to official',
    (tester) async {
      MoodiaryKVs.modelDownloadEndpoint.set('https://mirror.example.com');
      await pumpServices(tester);

      await tester.tap(find.text(l10n.app.servicesHfEndpoint));
      await tester.pumpAndSettle();
      expect(find.text('https://mirror.example.com'), findsOneWidget);
      await tester.tap(find.text(l10n.app.servicesHfCustomAddress));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(MField),
        'https://mirror2.example.com',
      );
      final okLabel = tester.element(find.byType(MField)).muiL10n.ok;
      await tester.tap(find.text(okLabel));
      await tester.pumpAndSettle();
      expect(
        MoodiaryKVs.modelDownloadEndpoint.get(),
        'https://mirror2.example.com',
      );

      await tester.tap(find.text(l10n.app.servicesHfEndpoint));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.app.servicesHfOfficial));
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.modelDownloadEndpoint.get(), '');
    },
  );

  testWidgets('map source toggles Tianditu key row', (tester) async {
    await pumpServices(tester);
    final mapRow = find.text(l10n.diary.mapSource);
    await tester.ensureVisible(mapRow);
    expect(find.text(l10n.diary.mapTiandituKey), findsNothing);

    await tester.tap(mapRow);
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(MobileServicesPage));
    await tester.tap(find.text(MapTileSource.tianditu.label(ctx)).last);
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.mapTileSource.get(), MapTileSource.tianditu.name);
    expect(find.text(l10n.diary.mapTiandituKey), findsOneWidget);

    await tester.tap(mapRow);
    await tester.pumpAndSettle();
    await tester.tap(find.text(MapTileSource.osm.label(ctx)).last);
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.mapTileSource.get(), MapTileSource.osm.name);
    expect(find.text(l10n.diary.mapTiandituKey), findsNothing);
  });
}
