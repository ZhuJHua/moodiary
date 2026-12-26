import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_backends.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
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
    'the select sets the default and a row opens editable model choices',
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
            customModels: const [
              CustomLlmModel(id: 'first'),
              CustomLlmModel(id: 'second'),
            ],
            sortOrder: i,
          ),
        );
      }
      await mount(tester);
      expect(find.text(l10n.assistant.providerCount(count: 2)), findsOneWidget);
      await tap(tester, l10n.assistant.modelProviderTitle);
      await tap(tester, 'Alpha');
      await tester.tap(find.text('Beta').last);
      await tester.pumpAndSettle();
      Future<LlmProvider?> active() async => defaultProviderOf(
        await providers.getAllProviders(),
        MoodiaryKVs.assistantActiveProviderId.get(),
      );
      expect((await active())?.name, 'Beta');
      await tester.tap(find.text('Beta').last);
      await tester.pumpAndSettle();
      expect(find.text('first'), findsOneWidget);
      expect(find.text('second'), findsOneWidget);
      // Set 'second' as default via its row menu
      final secondMenu = find.descendant(
        of: find.ancestor(
          of: find.text('second'),
          matching: find.byType(MListTile),
        ),
        matching: find.byIcon(LucideIcons.ellipsisVertical),
      );
      await tester.ensureVisible(secondMenu);
      await tester.pumpAndSettle();
      await tester.tap(secondMenu);
      await tester.pumpAndSettle();
      await tap(tester, l10n.assistant.makeDefault);
      await tap(tester, l10n.common.save);
      expect((await active())?.defaultModel, 'second');
      await tap(tester, l10n.assistant.modelProviderAdd);
      await tap(tester, l10n.common.custom);
      expect(find.text(l10n.assistant.modelProviderBaseUrl), findsOneWidget);
    },
  );
  testWidgets(
    'desktop custom provider edit supports adding, editing, and deleting custom models',
    (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
      addTearDown(() => LocaleSettings.setLocale(AppLocale.zh));
      await mount(tester, path: AssistantProvidersRoute.path);
      await tap(tester, l10n.assistant.modelProviderAdd);
      await tap(tester, l10n.common.custom);

      // Enter provider name
      await tester.enterText(find.byType(EditableText).first, 'My Proxy');
      await tester.pump();

      // Add a custom model via CustomModelEditSheet
      await tap(tester, l10n.assistant.customModelAdd);
      final sheetFields = find.descendant(
        of: find.byType(MSheetScaffold<CustomLlmModel>),
        matching: find.byType(EditableText),
      );
      await tester.enterText(sheetFields.first, 'deepseek-r1');
      await tester.enterText(sheetFields.at(1), 'DeepSeek R1');
      await tester.pump();

      // Change Context Window to 200K and Max Output to 16K
      await tap(tester, '128K');
      await tap(tester, '200K');
      await tap(tester, '8K');
      await tap(tester, '16K');

      // Enable Reasoning and Vision
      await tap(tester, l10n.assistant.modelProviderBadgeReasoning);
      await tap(tester, l10n.assistant.modelProviderBadgeVision);

      // Save model sheet
      await tester.tap(
        find.descendant(
          of: find.byType(MSheetScaffold<CustomLlmModel>),
          matching: find.text(l10n.common.save),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('DeepSeek R1'), findsOneWidget);
      expect(find.text(l10n.assistant.modelProviderDefault), findsOneWidget);
      expect(
        find.text(
          '200K / 16K · ${l10n.assistant.tool} · '
          '${l10n.assistant.modelProviderBadgeReasoning} · '
          '${l10n.assistant.modelProviderBadgeVision}',
        ),
        findsOneWidget,
      );

      // Tap row to edit and switch to a custom numeric context limit
      await tap(tester, 'DeepSeek R1');
      await tap(tester, '200K');
      await tap(tester, l10n.common.custom);
      final editFields = find.descendant(
        of: find.byType(MSheetScaffold<CustomLlmModel>),
        matching: find.byType(EditableText),
      );
      await tester.enterText(editFields.at(2), '96000');
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.byType(MSheetScaffold<CustomLlmModel>),
          matching: find.text(l10n.common.save),
        ),
      );
      await tester.pumpAndSettle();

      // Save provider
      await tap(tester, l10n.common.save);
      final saved = (await providers.getAllProviders()).single;
      expect(saved.name, 'My Proxy');
      expect(saved.defaultModel, 'deepseek-r1');
      expect(saved.customModels, [
        const CustomLlmModel(
          id: 'deepseek-r1',
          name: 'DeepSeek R1',
          contextLimit: 96000,
          outputLimit: 16384,
          toolCall: true,
          reasoning: true,
          attachment: true,
        ),
      ]);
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
  testWidgets(
    'sole cloud provider can be selected as default when activeId points to absent local provider',
    (tester) async {
      final sole = LlmProvider.create(
        name: 'SoleCloud',
        type: .openaiCompletions,
        baseUrl: '',
        defaultModel: 'first',
        customModels: const [CustomLlmModel(id: 'first')],
        sortOrder: 0,
      );
      await providers.upsertProvider(sole);
      await providers.setKey(sole.id, 'key');
      setAssistantDefault(localProviderId);
      await mount(tester, path: AssistantProvidersRoute.path);

      expect(find.text(l10n.assistant.defaultProvider), findsOneWidget);
      await tester.tap(find.byType(MSelect<LlmProvider>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SoleCloud').last);
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.assistantActiveProviderId.get(), sole.id);
    },
  );
}
