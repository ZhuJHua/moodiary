import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/application/model_picker_controller.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/application/provider_edit_controller.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/data/model_catalog_repository.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

class _Presets extends Fake implements LlmPresetRepository {}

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
  test('a pinned model wins over the saved choice and previewing a switch leaves it intact', () async {
    final selection = AssistantModelSelection(providers, _Presets());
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
    final fresh = AssistantModelSelection(providers, _Presets());
    addTearDown(fresh.dispose);
    await fresh.refresh(null);
    expect(fresh.provider?.id, text.id);
    expect(fresh.modelId, 'other');
    expect(fresh.ready, isFalse);
    expect(fresh.reasoningLevel, 'high');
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
      expect(editor.models, ['alpha', 'beta']);
      expect(editor.defaultModel, 'vision');
      expect(
        await editor.save(name: ' Updated ', baseUrl: '', apiKey: ' '),
        ProviderSaveResult.saved,
      );
      expect((await providers.getProvider(vision.id))!.models, [
        'alpha',
        'beta',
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
