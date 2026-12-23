import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/data/memory_repository.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_ml/moodiary_ml.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Presets extends Fake implements LlmPresetRepository {
  @override
  int get cachedAt => 0;
  @override
  Future<List<LlmProviderPreset>> load() async => const [];
}

class _Models extends Fake implements EmbeddingModelManager {
  @override
  EmbeddingModelSpec? get active => null;
}

void main() {
  late LlmProviderRepository providers;
  late MemoryRepository memories;
  late GoRouter router;
  setUpAll(setupPluralResolvers);
  setUp(() {
    final secure = MemorySecureKVStorage();
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(secure);
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    providers = LlmProviderRepository(db, secure);
    addTearDown(providers.dispose);
    memories = MemoryRepository(db);
  });
  Future<void> mount(
    WidgetTester tester, {
    String path = AssistantSettingRoute.path,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(620, 600);
    addTearDown(tester.view.reset);
    router = GoRouter(initialLocation: path, routes: desktopAssistantRoutes());
    addTearDown(router.dispose);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          llmProviderRepositoryProvider.overrideWithValue(providers),
          llmPresetRepositoryProvider.overrideWithValue(_Presets()),
          memoryRepositoryProvider.overrideWithValue(memories),
          embeddingModelManagerProvider.overrideWithValue(_Models()),
        ],
        child: TranslationProvider(
          child: MuiTestApp(
            navigatorKey: key,
            builder: (_, child) => MToastHost(navigatorKey: key, child: child!),
            density: const MuiDensity.pointer(),
            platform: .macOS,
            home: Router.withConfig(config: router),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final finder = find.text(label).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'tool details and memory editing use the assistant settings stack',
    (tester) async {
      await memories.put(MemoryEntry.create(category: 'goal', text: 'Walk'));
      await memories.put(MemoryEntry.create(category: 'theme', text: 'Music'));
      await mount(tester);
      expect(
        find.text(
          l10n.assistant.availableToolsCount(
            count: AssistantTool.values.length,
          ),
        ),
        findsOneWidget,
      );
      await tap(tester, l10n.assistant.builtInTools);
      expect(find.text(l10n.assistant.toolSearchTitle), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text(l10n.assistant.memoryCount(count: 2)), findsOneWidget);
      await tap(tester, l10n.assistant.savedMemories);
      await tester.enterText(find.byType(EditableText), 'mus');
      await tester.pumpAndSettle();
      expect(find.text('Walk'), findsNothing);
      await tap(tester, 'Music');
      await tester.enterText(find.byType(EditableText).last, 'Music lessons');
      await tester.pump();
      await tap(tester, l10n.common.save);
      expect(
        (await memories.getAll()).map((e) => e.text),
        contains('Music lessons'),
      );
    },
  );
  testWidgets('Cmd+S saves notes and updates the preview', (tester) async {
    await mount(tester);
    await tap(tester, l10n.assistant.notesTitle);
    await tester.enterText(find.byType(EditableText), 'Hello\nworld');
    await tester.pump();
    expect(find.text('11 / $assistantUserNotesMaxChars'), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.assistantUserNotes.get(), 'Hello\nworld');
    expect(find.text('Hello'), findsOneWidget);
  });
  testWidgets(
    'provider hover sets default and row opens editable model choices',
    (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
      addTearDown(() => LocaleSettings.setLocale(AppLocale.zh));
      for (final (i, name) in ['Alpha', 'Beta'].indexed) {
        await providers.upsertProvider(
          LlmProvider.create(
            name: name,
            type: .openaiCompletions,
            baseUrl: '',
            defaultModel: 'first',
            models: ['first', 'second'],
            sortOrder: i,
          ),
        );
      }
      await mount(tester);
      expect(find.text(l10n.assistant.providerCount(count: 2)), findsOneWidget);
      await tap(tester, l10n.assistant.modelProviderTitle);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Beta')));
      await tester.pumpAndSettle();
      await tap(tester, l10n.assistant.makeDefault);
      expect((await providers.getActiveProvider())?.name, 'Beta');
      await tap(tester, 'Beta');
      await tap(tester, 'first');
      await tap(tester, 'second');
      await tap(tester, l10n.common.save);
      expect((await providers.getActiveProvider())?.defaultModel, 'second');
      await tap(tester, l10n.assistant.modelProviderAdd);
      await tap(tester, l10n.common.custom);
      expect(find.text(l10n.assistant.modelProviderBaseUrl), findsOneWidget);
    },
  );
  testWidgets('weather key stays masked and can be cleared', (tester) async {
    await MoodiarySecureKVs.qweatherKey.set('secret-value');
    await mount(tester, path: ServicesRoute.path);
    expect(find.text(l10n.app.servicesAssistant), findsNothing);
    expect(find.text(l10n.common.configured), findsOneWidget);
    await tap(tester, l10n.assistant.modelProviderApiKey);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).obscureText,
      isTrue,
    );
    await tester.enterText(find.byType(EditableText), '');
    await tap(tester, l10n.common.save);
    expect(await MoodiarySecureKVs.qweatherKey.get(), isNull);
  });
}
