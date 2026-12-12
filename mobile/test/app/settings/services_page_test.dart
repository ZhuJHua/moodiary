import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_ml/moodiary_ml.dart';
import 'package:moodiary_mobile/app/settings/presentation/services_page.dart';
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

  Future<void> pumpServices(
    WidgetTester tester, {
    MuiDensity density = const MuiDensity.touch(),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1200);
    addTearDown(tester.view.reset);
    final models = _Models();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [embeddingModelManagerProvider.overrideWithValue(models)],
        child: TranslationProvider(
          child: MuiTestApp(density: density, home: const ServicesPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'semantic model sheet groups the active model, keeps leading icons in pointer density, and disables',
    (tester) async {
      await pumpServices(tester, density: const MuiDensity.pointer());
      final entry = find.text(l10n.app.semanticModelTitle);
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      final sheet = find.byType(MSheetScaffold<void>);
      final scaffold = tester.widget<MSheetScaffold<void>>(sheet);
      expect(scaffold.title, l10n.app.semanticPickTitle);
      expect(scaffold.icon, LucideIcons.cpu);
      final group = find.descendant(
        of: sheet,
        matching: find.byType(MListGroup),
      );
      expect(tester.widget<MListGroup>(group).showLeadingIcons, isTrue);
      expect(
        find.descendant(
          of: group,
          matching: find.byIcon(LucideIcons.circleCheck),
        ),
        findsOneWidget,
      );
      final rows = tester.widgetList<MListTile>(
        find.descendant(of: group, matching: find.byType(MListTile)),
      );
      expect(
        rows
            .singleWhere(
              (row) => row.title == embeddingModelCatalog.first.displayName,
            )
            .onTap,
        isNull,
      );
      expect(
        rows
            .singleWhere((row) => row.title == l10n.app.semanticDisableTitle)
            .onTap,
        isNotNull,
      );
    },
  );

  testWidgets(
    'model download endpoint menu supports editing an existing custom URL and resetting to official',
    (tester) async {
      MoodiaryKVs.modelDownloadEndpoint.set('https://mirror.example.com');
      await pumpServices(tester);

      // Tapping Custom even when already configured still opens MAlert.prompt.
      await tester.tap(find.text(l10n.app.servicesHfEndpoint));
      await tester.pumpAndSettle();
      expect(find.text('https://mirror.example.com'), findsOneWidget);
      await tester.tap(find.text(l10n.app.servicesHfCustomAddress));
      await tester.pumpAndSettle();
      expect(find.byType(MField), findsOneWidget);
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

      // Tapping Official resets immediately without opening a prompt.
      await tester.tap(find.text(l10n.app.servicesHfEndpoint));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.app.servicesHfOfficial));
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.modelDownloadEndpoint.get(), '');
    },
  );

  testWidgets('map source uses inline select and toggles Tianditu key row', (
    tester,
  ) async {
    await pumpServices(tester);
    final mapRow = find.text(l10n.diary.mapSource);
    await tester.ensureVisible(mapRow);
    expect(find.text(l10n.diary.mapTiandituKey), findsNothing);

    await tester.tap(mapRow);
    await tester.pumpAndSettle();
    await tester.tap(find.text(MapTileSource.tianditu.label).last);
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.mapTileSource.get(), MapTileSource.tianditu.name);
    expect(find.text(l10n.diary.mapTiandituKey), findsOneWidget);

    await tester.tap(mapRow);
    await tester.pumpAndSettle();
    await tester.tap(find.text(MapTileSource.osm.label).last);
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.mapTileSource.get(), MapTileSource.osm.name);
    expect(find.text(l10n.diary.mapTiandituKey), findsNothing);
  });
}
