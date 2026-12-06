import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
  testWidgets(
    'semantic model sheet groups the active model and disable action',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      SecureKVStore.installForTesting(MemorySecureKVStorage());
      addTearDown(KVStore.resetForTesting);
      addTearDown(SecureKVStore.resetForTesting);
      MoodiaryKVs.assistantEnabled.set(false);
      final models = _Models();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [embeddingModelManagerProvider.overrideWithValue(models)],
          child: TranslationProvider(
            child: const MuiTestApp(home: ServicesPage()),
          ),
        ),
      );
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
      final rows = tester.widgetList<MListTile>(
        find.descendant(of: group, matching: find.byType(MListTile)),
      );
      expect(
        rows.singleWhere((row) => row.title == models.active.displayName).onTap,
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
}
