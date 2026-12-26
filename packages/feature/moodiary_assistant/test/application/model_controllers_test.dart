import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/application/model_picker_controller.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/application/provider_edit_controller.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_backends.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/impl/cloud_assistant.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/data/model_catalog_repository.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

class _Presets extends Fake implements LlmPresetRepository {}

class _Service extends Fake implements AssistantService {}

class _LocalBackend extends Fake implements AssistantBackend {
  bool installed = true;

  LlmProvider get _provider => LlmProvider(
    id: localProviderId,
    name: 'Local',
    type: 'local',
    baseUrl: '',
    defaultModel: 'local-9b',
    createdAt: DateTime.utc(1970),
    sortOrder: -1,
    models: const ['local-9b'],
    toolCall: true,
    reasoning: true,
  );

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
  Future<List<LlmProvider>> providers() async => installed ? [_provider] : [];

  @override
  Future<LlmProvider?> provider(String id) async =>
      installed && id == localProviderId ? _provider : null;

  @override
  bool offers(LlmProvider provider, String model) =>
      provider.models.contains(model);

  @override
  Future<bool> ready(LlmProvider provider, String model) async =>
      installed && offers(provider, model);

  @override
  int systemTokens({required bool tools, required bool memory}) => 1350;

  @override
  AssistantModel describe(LlmProvider provider, String model) => (
    id: model,
    preset: null,
    levels: const [reasoningOnValue],
    contextLimit: assistantDefaultContextBudget,
    tools: true,
    images: false,
    missing: !offers(provider, model),
    catalogMissing: false,
  );
}

class _Catalog extends Fake implements ModelCatalogRepository {
  final response = Completer<List<String>>();
  String? usedKey;
  @override
  Future<List<String>> fetch({
    required AssistantProviderType protocol,
    required String baseUrl,
    required String apiKey,
  }) {
    usedKey = apiKey;
    return response.future;
  }
}

void main() {
  late LlmProviderRepository providers;
  final vision = LlmProvider.create(
    name: 'Vision',
    type: .openaiCompletions,
    baseUrl: '',
    defaultModel: 'vision',
    sortOrder: 0,
    attachment: true,
  );
  final text = LlmProvider.create(
    name: 'Text',
    type: .openaiCompletions,
    baseUrl: '',
    defaultModel: 'text',
    customModels: const [CustomLlmModel(id: 'other', contextLimit: 8000)],
    sortOrder: 1,
    reasoning: true,
    attachment: false,
  );
  setUp(() async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    providers = LlmProviderRepository(db, MemorySecureKVStorage());
    addTearDown(providers.dispose);
    await providers.upsertProvider(vision);
    await providers.upsertProvider(text);
    await providers.setKey(vision.id, 'secret');
  });
  AssistantBackends backends() =>
      AssistantBackends(CloudAssistant(_Service(), providers, _Presets()));

  test('a pinned model wins over the saved choice and previewing a switch leaves it intact', () async {
    final selection = AssistantModelSelection(backends(), _Presets());
    addTearDown(selection.dispose);
    final choice = (providerId: text.id, modelId: 'other', level: 'high');
    selection.remember(choice);
    await selection.refresh(
      ChatSession.create(providerId: vision.id, model: 'pinned'),
    );
    expect(selection.modelId, 'pinned');
    expect(selection.canSendImage, isTrue);
    expect(selection.ready, isTrue);
    final impact = await selection.impact(
      choice,
      history: [
        AssistantTurn.user('a', imageName: 'x.png'),
        AssistantTurn.user('b'),
      ],
      pending: true,
      inputTokens: assistantDefaultContextBudget,
    );
    expect(impact, (images: 1, dropPending: true, smallerContext: true));
    expect(selection.modelId, 'pinned');
    final fresh = AssistantModelSelection(backends(), _Presets());
    addTearDown(fresh.dispose);
    await fresh.refresh(null);
    expect(fresh.provider?.id, text.id);
    expect(fresh.modelId, 'other');
    expect(fresh.ready, isFalse);
    expect(fresh.reasoningLevel, 'high');
    setAssistantDefault(vision.id);
    await fresh.refresh(null);
    expect(fresh.provider?.id, vision.id);
    expect(fresh.modelId, 'vision');
  });

  test('a local draft stays off cloud when the local model disappears until switched explicitly', () async {
    final local = _LocalBackend()..installed = false;
    final cloud = CloudAssistant(_Service(), providers, _Presets());

    // Fresh start without a local model still falls back to cloud.
    final cloudStart = AssistantModelSelection(
      AssistantBackends(cloud, local),
      _Presets(),
    );
    addTearDown(cloudStart.dispose);
    await cloudStart.refresh(null);
    expect(cloudStart.provider?.id, vision.id);

    // Fresh start with local installed resolves to local, and removing it
    // keeps the draft off cloud across repeated refreshes.
    local.installed = true;
    final localDraft = AssistantModelSelection(
      AssistantBackends(cloud, local),
      _Presets(),
    );
    addTearDown(localDraft.dispose);
    await localDraft.refresh(null);
    expect(localDraft.provider?.id, localProviderId);
    expect(localDraft.ready, isTrue);

    local.installed = false;
    await localDraft.refresh(null);
    expect(localDraft.provider, isNull);
    expect(localDraft.ready, isFalse);

    await localDraft.refresh(null);
    expect(localDraft.provider, isNull);
    expect(localDraft.ready, isFalse);

    // Reinstalling the local model recovers the draft.
    local.installed = true;
    await localDraft.refresh(null);
    expect(localDraft.provider?.id, localProviderId);
    expect(localDraft.ready, isTrue);

    // Explicit switch moves cleanly to cloud even when local is gone.
    local.installed = false;
    await localDraft.refresh(null);
    expect(localDraft.provider, isNull);
    localDraft.remember((
      providerId: vision.id,
      modelId: 'vision',
      level: null,
    ));
    await localDraft.refresh(null);
    expect(localDraft.provider?.id, vision.id);
    expect(localDraft.ready, isTrue);
  });
  test(
    'fetch merges manual models and uses the saved key without overwriting it',
    () async {
      final editor = ProviderEditController(
        providers,
        _Presets(),
        id: vision.id,
      );
      addTearDown(editor.dispose);
      await editor.load();
      final catalog = _Catalog();
      final result = editor.fetchModels(catalog, apiKey: '', baseUrl: '');
      editor.addModel(' beta ');
      catalog.response.complete(['alpha', 'beta']);
      expect(await result, 2);
      expect(catalog.usedKey, 'secret');
      expect(editor.customModels.map((m) => m.id), ['vision', 'beta', 'alpha']);
      expect(editor.defaultModel, 'vision');
      expect(
        await editor.save(name: ' Updated ', baseUrl: '', apiKey: ' '),
        ProviderSaveResult.saved,
      );
      expect((await providers.getProvider(vision.id))!.models, [
        'vision',
        'beta',
        'alpha',
      ]);
      expect(await providers.getKey(vision.id), 'secret');
    },
  );
  test(
    'picker deduplicates pending refresh and ignores its result after disposal',
    () async {
      final response = Completer<List<ProviderModels>>();
      var requests = 0;
      final picker = ModelPickerController(
        groups: const [],
        catalogUpdatedAt: 0,
        providerId: text.id,
        modelId: 'text',
        level: null,
        onDownloadCatalog: () {
          requests++;
          return response.future;
        },
      );
      final pending = picker.download();
      await picker.download();
      expect(requests, 1);
      picker.dispose();
      response.complete([(provider: text, options: const [], hasKey: true)]);
      await pending;
      expect(picker.groups, isEmpty);
      expect(picker.catalogUpdatedAt, 0);
    },
  );
}
