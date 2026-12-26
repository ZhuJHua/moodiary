import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/chat_repository.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;

AssistantToolContext testToolContext(
  MoodiaryDatabase db, {
  SemanticSearch? semantic,
}) => AssistantToolContext(
  diaries: DiaryRepository(db),
  tags: TagRepository(db),
  categories: CategoryRepository(db),
  insights: MoodInsightsRepository(db),
  memory: MemoryRepository(db),
  semantic: semantic,
  heifDecoder: null,
);

class FakePresets extends Fake implements LlmPresetRepository {
  FakePresets([this._presets = const []]);
  final List<LlmProviderPreset> _presets;

  @override
  int get cachedAt => _presets.isEmpty ? 0 : 1;

  @override
  List<LlmProviderPreset> cachedPresets() => _presets;

  @override
  Future<List<LlmProviderPreset>> load() async => _presets;
}

class FakeProviders extends Fake implements LlmProviderRepository {
  @override
  Future<String?> getKey(String id) async => 'k';
}

class FakeLocalBackend extends Fake implements AssistantBackend {
  FakeLocalBackend({
    this.models = const ['local-16k'],
    this.contextLimit = 16384,
    this.reasoning = false,
    this.levelsOf,
    this.sizeOf,
    this.onReply,
    this.onComplete,
    this.compactionSummary = 'Facts:\n- Local summary',
  }) : _provider = LlmProvider(
         id: localProviderId,
         name: 'On device',
         type: 'local',
         baseUrl: '',
         defaultModel: models.first,
         models: models,
         createdAt: DateTime.utc(1970),
         sortOrder: -1,
         toolCall: true,
         reasoning: reasoning,
       );

  final List<String> models;
  int contextLimit;
  final bool reasoning;
  final List<String> Function(String model)? levelsOf;
  final String? Function(String model)? sizeOf;
  final Stream<AssistantStreamEvent> Function(AssistantTurnRequest)? onReply;
  final Stream<AssistantStreamEvent> Function(AssistantTask)? onComplete;
  String compactionSummary;

  final warmUps = <(String providerId, String model)>[];
  final requests = <AssistantTurnRequest>[];
  final tasks = <AssistantTask>[];
  final LlmProvider _provider;

  @override
  AssistantTraits get traits => const AssistantTraits(
    keepsChats: true,
    confirmsMemory: true,
    keepsToolResults: true,
    serial: true,
    images: false,
    offline: true,
  );

  @override
  String get notReadyMessage => l10n.assistant.localUnavailable;

  @override
  String? get modelMissingMessage => l10n.assistant.localModelMissing;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<LlmProvider>> providers() async => [_provider];

  @override
  Future<LlmProvider?> provider(String id) async => _provider;

  @override
  bool offers(LlmProvider provider, String model) => models.contains(model);

  @override
  Future<bool> ready(LlmProvider provider, String model) async =>
      offers(provider, model);

  @override
  void warmUp(LlmProvider provider, String model) =>
      warmUps.add((provider.id, model));

  @override
  List<ModelOption> options(LlmProvider provider) => [
    for (final id in models)
      ModelOption(
        id: id,
        label: id,
        preset: null,
        levels: levelsOf?.call(id) ?? const [],
        size: sizeOf?.call(id),
      ),
  ];

  @override
  int systemTokens({required bool tools, required bool memory}) => 1350;

  @override
  AssistantModel describe(LlmProvider provider, String model) => (
    id: model,
    preset: null,
    levels: levelsOf?.call(model) ?? const [],
    contextLimit: contextLimit,
    tools: true,
    images: false,
    missing: !offers(provider, model),
    catalogMissing: false,
  );

  @override
  Stream<AssistantStreamEvent> complete(AssistantTask task) {
    tasks.add(task);
    return onComplete?.call(task) ??
        Stream.value(AssistantStreamEvent.text(compactionSummary));
  }

  @override
  Stream<AssistantStreamEvent> reply(AssistantTurnRequest request) {
    requests.add(request);
    if (onReply != null) return onReply!(request);
    return () async* {
      yield const AssistantStreamEvent.text('Local reply');
      yield const AssistantStreamEvent.turn(
        finishReason: 'stop',
        inputTokens: 4000,
      );
      yield const AssistantStreamEvent.usage(4000, 200);
    }();
  }
}

Future<void> mountAssistantApp(
  WidgetTester tester, {
  required MoodiaryDatabase db,
  required ChatRepository chats,
  required LlmProviderRepository providers,
  required AssistantService service,
  required Widget home,
  LlmPresetRepository? presets,
  AssistantBackend? device,
  List<Override> extraOverrides = const [],
  bool mobile = false,
  bool settle = true,
  bool withToast = false,
  TargetPlatform platform = .macOS,
  Brightness brightness = .light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = mobile
      ? const Size(390, 844)
      : const Size(1200, 860);
  addTearDown(tester.view.reset);

  final navKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        moodiaryDatabaseProvider.overrideWithValue(db),
        chatRepositoryProvider.overrideWithValue(chats),
        llmProviderRepositoryProvider.overrideWithValue(providers),
        llmPresetRepositoryProvider.overrideWithValue(presets ?? FakePresets()),
        assistantServiceProvider.overrideWithValue(service),
        if (device != null) localAssistantProvider.overrideWithValue(device),
        ...extraOverrides,
      ],
      child: TranslationProvider(
        child: MuiTestApp(
          navigatorKey: withToast ? navKey : null,
          builder: withToast
              ? (_, child) => MToastHost(navigatorKey: navKey, child: child!)
              : null,
          density: mobile
              ? const MuiDensity.touch()
              : const MuiDensity.pointer(),
          platform: platform,
          brightness: brightness,
          home: home,
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}
