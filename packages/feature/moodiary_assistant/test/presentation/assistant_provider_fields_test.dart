import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/presentation/assistant_provider_edit_page.dart';
import 'package:moodiary_assistant/src/presentation/assistant_provider_list_page.dart';
import 'package:moodiary_assistant/src/presentation/assistant_provider_picker_page.dart';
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
  testWidgets('供应商只显示一个手柄，放下后保存到数据库并可重载', (tester) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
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
        _host(const AssistantProviderListPage(), providers: providers),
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
    await tester.pumpWidget(_host(const AssistantProviderPickerPage()));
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
      _host(const AssistantProviderEditPage(id: 'id'), providers: providers),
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
    expect(
      tester.widget<EditableText>(name).textInputAction,
      TextInputAction.next,
    );
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(tester.widget<EditableText>(name).focusNode.hasFocus, isFalse);
    final protocol = find.bySemanticsLabel(
      l10n.assistant.protocolOpenAiResponses,
    );
    expect(
      tester.getSemantics(protocol).flagsCollection.isSelected == .isTrue,
      isFalse,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(
      tester.getSemantics(protocol).flagsCollection.isSelected == .isTrue,
      isTrue,
    );
    await tester.tap(find.text(l10n.common.save));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(modelNotice, findsOneWidget);
    expect(providers.saved, isNull);
    expect(find.byType(AssistantProviderEditPage), findsOneWidget);
  });

  for (final configured in [false, true]) {
    testWidgets('API key configured=$configured 时的提示、焦点和保存', (tester) async {
      final providers = _Providers(configured ? 'existing' : null);
      await tester.pumpWidget(
        _host(const AssistantProviderEditPage(id: 'id'), providers: providers),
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
      expect(tester.widget<EditableText>(key).controller.text, isEmpty);
      await tester.enterText(inputs.first, ' Renamed ');
      await tester.enterText(inputs.at(1), ' https://example.com ');
      await tester.enterText(key, configured ? '   ' : ' new-key ');
      await tester.pump();
      expect(tester.widget<EditableText>(key).obscureText, isTrue);
      await tester.tap(find.byIcon(LucideIcons.eyeOff));
      await tester.pump();
      expect(tester.widget<EditableText>(key).obscureText, isFalse);
      expect(tester.widget<EditableText>(key).focusNode.hasFocus, isTrue);
      await tester.tap(find.text(l10n.common.save));
      await tester.pumpAndSettle();
      expect(providers.saved?.id, 'id');
      expect(providers.saved?.name, 'Renamed');
      expect(providers.saved?.baseUrl, 'https://example.com');
      expect(providers.saved?.defaultModel, 'model');
      expect(providers.writtenKey, configured ? isNull : 'new-key');
    });
  }
}
