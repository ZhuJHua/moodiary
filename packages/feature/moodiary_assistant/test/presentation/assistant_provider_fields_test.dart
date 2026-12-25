import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/presentation/provider/custom_model_edit_sheet.dart';
import 'package:moodiary_assistant/src/presentation/provider/mobile_assistant_provider_edit_page.dart';
import 'package:moodiary_assistant/src/presentation/provider/mobile_assistant_provider_list_page.dart';
import 'package:moodiary_assistant/src/presentation/provider/mobile_assistant_provider_picker_page.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Providers extends Fake implements LlmProviderRepository {
  _Providers(this.key, {this.model = 'model'});

  final String? key;
  final String model;
  String? writtenKey;
  LlmProvider? saved;

  @override
  Future<LlmProvider> getProvider(String id) async => LlmProvider.create(
    name: 'Original',
    type: .openaiCompletions,
    baseUrl: '',
    defaultModel: model,
    customModels: [if (model.isNotEmpty) CustomLlmModel(id: model)],
    sortOrder: 0,
  ).copyWith(id: id);

  @override
  Future<String?> getKey(String id) async => key;

  @override
  Future<void> setKey(String id, String value) async => writtenKey = value;

  @override
  Future<void> upsertProvider(LlmProvider provider) async => saved = provider;
}

class _Presets extends Fake implements LlmPresetRepository {
  @override
  int get cachedAt => 0;

  @override
  Future<List<LlmProviderPreset>> load() async => const [
    LlmProviderPreset(id: 'alpha', name: 'Alpha', models: []),
    LlmProviderPreset(id: 'beta', name: 'Beta', models: []),
  ];
}

Widget _host(Widget page, {LlmProviderRepository? providers}) {
  final navigatorKey = GlobalKey<NavigatorState>();
  return ProviderScope(
    retry: (_, _) => null,
    overrides: [
      if (providers != null)
        llmProviderRepositoryProvider.overrideWithValue(providers),
      llmPresetRepositoryProvider.overrideWithValue(_Presets()),
    ],
    child: TranslationProvider(
      child: MuiTestApp(
        navigatorKey: navigatorKey,
        builder: (_, child) =>
            MToastHost(navigatorKey: navigatorKey, child: child!),
        home: page,
      ),
    ),
  );
}

void main() {
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
  });

  testWidgets('供应商只显示一个手柄，放下后保存到数据库并可重载', (tester) async {
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final providers = LlmProviderRepository(db, MemorySecureKVStorage());
    addTearDown(providers.dispose);
    for (final (index, name) in ['Alpha', 'Bravo', 'Charlie'].indexed) {
      await providers.upsertProvider(
        LlmProvider.create(
          name: name,
          type: .openaiCompletions,
          baseUrl: '',
          defaultModel: 'model',
          sortOrder: index,
        ),
      );
    }
    Future<void> open() async {
      await tester.pumpWidget(
        _host(const MobileAssistantProviderListPage(), providers: providers),
      );
      await tester.pumpAndSettle();
    }

    Future<List<String>> saved() async => [
      for (final provider in await providers.getAllProviders()) provider.name,
    ];
    await open();
    final handles = find.byIcon(LucideIcons.gripVertical);
    expect(handles, findsNWidgets(3));
    final start = tester.getCenter(handles.first);
    final end = tester.getCenter(handles.last);
    final gesture = await tester.startGesture(
      start,
      kind: PointerDeviceKind.mouse,
    );
    for (var step = 1; step <= 12; step++) {
      await gesture.moveTo(Offset.lerp(start, end, step / 12)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(await saved(), ['Alpha', 'Bravo', 'Charlie']);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(await saved(), ['Bravo', 'Charlie', 'Alpha']);
    await tester.pumpWidget(const SizedBox());
    await open();
    final positions = [
      for (final name in ['Bravo', 'Charlie', 'Alpha'])
        tester.getCenter(find.text(name)).dy,
    ];
    expect(positions, orderedEquals([...positions]..sort()));
  });

  testWidgets('供应商搜索忽略大小写和首尾空格，清除后恢复所有选项', (tester) async {
    await tester.pumpWidget(_host(const MobileAssistantProviderPickerPage()));
    await tester.pumpAndSettle();
    final search = find.byType(EditableText);
    await tester.enterText(search, '  ALP  ');
    await tester.pump();
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsNothing);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pump();
    expect(tester.widget<EditableText>(search).controller.text, isEmpty);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('保存时校验名称，修正后仍需默认模型', (tester) async {
    final providers = _Providers(null, model: '');
    await tester.pumpWidget(
      _host(
        const MobileAssistantProviderEditPage(id: 'id'),
        providers: providers,
      ),
    );
    await tester.pumpAndSettle();
    final name = find.byType(EditableText).first;
    await tester.enterText(name, '  ');
    await tester.pump();
    final error = find.text(l10n.assistant.modelProviderNeedName);
    final modelNotice = find.descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.liveRegion == true,
      ),
      matching: find.text(l10n.assistant.modelProviderNeedModel),
    );
    expect(error, findsNothing);
    await tester.tap(find.text(l10n.common.save));
    await tester.pump();
    expect(error, findsOneWidget);
    expect(modelNotice, findsNothing);
    await tester.enterText(name, 'Renamed');
    await tester.pump();
    expect(error, findsNothing);
    await tester.tap(find.text(l10n.common.save));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(modelNotice, findsOneWidget);
    expect(providers.saved, isNull);
    expect(find.byType(MobileAssistantProviderEditPage), findsOneWidget);
  });

  for (final configured in [false, true]) {
    testWidgets('API key configured=$configured 时的提示和保存', (tester) async {
      final providers = _Providers(configured ? 'existing' : null);
      await tester.pumpWidget(
        _host(
          const MobileAssistantProviderEditPage(id: 'id'),
          providers: providers,
        ),
      );
      await tester.pumpAndSettle();
      final inputs = find.byType(EditableText);
      final key = inputs.at(2);
      expect(
        find.text(
          configured
              ? l10n.assistant.modelProviderApiKeyHintSet
              : l10n.assistant.modelProviderApiKeyHintUnset,
        ),
        findsOneWidget,
      );
      await tester.enterText(inputs.first, ' Renamed ');
      await tester.enterText(inputs.at(1), ' https://example.com ');
      await tester.enterText(key, configured ? '   ' : ' new-key ');
      await tester.pump();
      await tester.tap(find.text(l10n.common.save));
      await tester.pumpAndSettle();
      expect(providers.saved?.id, 'id');
      expect(providers.saved?.name, 'Renamed');
      expect(providers.saved?.baseUrl, 'https://example.com');
      expect(providers.saved?.defaultModel, 'model');
      expect(providers.writtenKey, configured ? isNull : 'new-key');
    });
  }

  testWidgets('移动端自定义供应商支持添加、编辑、设默认与删除模型', (tester) async {
    final providers = _Providers('existing', model: '');
    await tester.pumpWidget(
      _host(
        const MobileAssistantProviderEditPage(id: 'id'),
        providers: providers,
      ),
    );
    await tester.pumpAndSettle();

    // Add first model via CustomModelEditSheet
    final addButton = find.text(l10n.assistant.customModelAdd);
    await tester.ensureVisible(addButton);
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    final sheetInputs = find.descendant(
      of: find.byType(MSheetScaffold<CustomLlmModel>),
      matching: find.byType(EditableText),
    );
    await tester.enterText(sheetInputs.first, 'model-a');
    await tester.enterText(sheetInputs.at(1), 'Model A');
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(MSheetScaffold<CustomLlmModel>),
        matching: find.text(l10n.common.save),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Model A'), findsOneWidget);
    expect(find.text(l10n.assistant.modelProviderDefault), findsOneWidget);
    expect(find.text('128K / 8K · ${l10n.assistant.tool}'), findsOneWidget);

    // Add second model with Reasoning enabled
    await tester.ensureVisible(addButton);
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    final secondInputs = find.descendant(
      of: find.byType(MSheetScaffold<CustomLlmModel>),
      matching: find.byType(EditableText),
    );
    await tester.enterText(secondInputs.first, 'model-b');
    await tester.pump();
    final reasoningToggle = find.descendant(
      of: find.byType(MSheetScaffold<CustomLlmModel>),
      matching: find.text(l10n.assistant.modelProviderBadgeReasoning),
    );
    await tester.ensureVisible(reasoningToggle);
    await tester.pumpAndSettle();
    await tester.tap(reasoningToggle);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(MSheetScaffold<CustomLlmModel>),
        matching: find.text(l10n.common.save),
      ),
    );
    await tester.pumpAndSettle();

    // Set model-b as default and delete model-a
    final menuB = find.descendant(
      of: find.ancestor(
        of: find.text('model-b'),
        matching: find.byType(MListTile),
      ),
      matching: find.byIcon(LucideIcons.ellipsisVertical),
    );
    await tester.ensureVisible(menuB);
    await tester.pumpAndSettle();
    await tester.tap(menuB);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.assistant.makeDefault));
    await tester.pumpAndSettle();

    final menuA = find.descendant(
      of: find.ancestor(
        of: find.text('Model A'),
        matching: find.byType(MListTile),
      ),
      matching: find.byIcon(LucideIcons.ellipsisVertical),
    );
    await tester.ensureVisible(menuA);
    await tester.pumpAndSettle();
    await tester.tap(menuA);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.common.delete));
    await tester.pumpAndSettle();

    expect(find.text('Model A'), findsNothing);
    expect(find.text('model-b'), findsOneWidget);

    await tester.tap(find.text(l10n.common.save));
    await tester.pumpAndSettle();
    expect(providers.saved?.defaultModel, 'model-b');
    expect(providers.saved?.customModels, [
      const CustomLlmModel(
        id: 'model-b',
        contextLimit: 128000,
        outputLimit: 8192,
        toolCall: true,
        reasoning: true,
        attachment: false,
      ),
    ]);
  });

  testWidgets(
    'CustomModelEditSheet resets prefill to defaults when typing past a catalog match',
    (tester) async {
      CustomLlmModel? result;
      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            home: Builder(
              builder: (context) => MButton(
                label: 'open',
                onPressed: () async {
                  result = await showCustomModelEditSheet(
                    context,
                    lookupPreset: (id) => id.trim() == 'gpt-4o'
                        ? const CustomLlmModel(
                            id: 'gpt-4o',
                            contextLimit: 200000,
                            outputLimit: 16384,
                            toolCall: true,
                            reasoning: true,
                            attachment: true,
                          )
                        : null,
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final idField = find
          .descendant(
            of: find.byType(MSheetScaffold<CustomLlmModel>),
            matching: find.byType(EditableText),
          )
          .first;
      await tester.enterText(idField, 'gpt-4o');
      await tester.pump();
      expect(find.text('200K'), findsOneWidget);

      // Typing past the match resets to 128K/8K/toolCall:true defaults.
      await tester.enterText(idField, 'gpt-4o-private');
      await tester.pump();
      expect(find.text('128K'), findsOneWidget);
      expect(find.text('8K'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(MSheetScaffold<CustomLlmModel>),
          matching: find.text(l10n.common.save),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        result,
        const CustomLlmModel(
          id: 'gpt-4o-private',
          contextLimit: 128000,
          outputLimit: 8192,
          toolCall: true,
          reasoning: false,
          attachment: false,
        ),
      );
    },
  );

  testWidgets(
    'CustomModelEditSheet shows inline validation errors for 0 limit and output > context',
    (tester) async {
      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            home: Builder(
              builder: (context) => MButton(
                label: 'open',
                onPressed: () => showCustomModelEditSheet(context),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final sheet = find.byType(MSheetScaffold<CustomLlmModel>);
      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(EditableText)).first,
        'my-model',
      );
      await tester.pump();

      // Select custom context and enter 0 -> inline invalid error.
      await tester.tap(find.text('128K'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.common.custom));
      await tester.pumpAndSettle();
      final ctxField = find
          .descendant(of: sheet, matching: find.byType(EditableText))
          .at(2);
      await tester.enterText(ctxField, '0');
      await tester.pump();
      expect(find.text(l10n.assistant.customModelLimitInvalid), findsOneWidget);

      // Enter 4096 context while output is 8K (8192 > 4096) -> output > context error.
      await tester.enterText(ctxField, '4096');
      await tester.pump();
      expect(
        find.text(l10n.assistant.customModelOutputExceedsContext),
        findsOneWidget,
      );
    },
  );
}
