import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/provider_edit_controller.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/impl/cloud_assistant.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/data/model_catalog_repository.dart';
import 'package:moodiary_assistant/src/data/model_resolver.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

class _Presets extends Fake implements LlmPresetRepository {
  _Presets([this._presets = const []]);
  final List<LlmProviderPreset> _presets;

  @override
  int get cachedAt => _presets.isEmpty ? 0 : 1;

  @override
  List<LlmProviderPreset> cachedPresets() => _presets;

  @override
  Future<List<LlmProviderPreset>> load() async => _presets;
}

class _CapturingService extends Fake implements AssistantService {
  final requests = <AssistantChatRequest>[];

  @override
  Stream<AssistantStreamEvent> chat(AssistantChatRequest request) {
    requests.add(request);
    return const Stream.empty();
  }
}

class _Catalog extends Fake implements ModelCatalogRepository {
  _Catalog(this.ids);
  final List<String> ids;

  @override
  Future<List<String>> fetch({
    required AssistantProviderType protocol,
    required String baseUrl,
    required String apiKey,
  }) async => ids;
}

class _UnusedHttp extends Fake implements IHttpClient {}

void main() {
  late MoodiaryDatabase db;
  late LlmProviderRepository repo;

  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    repo = LlmProviderRepository(db, MemorySecureKVStorage());
    addTearDown(repo.dispose);
  });

  group('LlmProviderRepository custom models backward compatibility', () {
    test(
      'parses legacy string array models_json with 128K/8K defaults',
      () async {
        await db
            .into(db.llmProviders)
            .insert(
              LlmProvidersCompanion.insert(
                id: 'legacy-1',
                name: 'Legacy',
                type: AssistantProviderType.openaiCompletions.id,
                baseUrl: 'https://example.com/v1',
                defaultModel: 'gpt-4o',
                createdAt: dbTime(DateTime.utc(2026)),
                sortOrder: 0,
                presetId: const Value(''),
                modelsJson: Value(jsonEncode(['gpt-4o', 'o3-mini'])),
                toolCall: const Value(1),
                reasoning: const Value(1),
                attachment: const Value(0),
              ),
            );

        final loaded = await repo.getProvider('legacy-1');
        expect(loaded, isNotNull);
        expect(loaded!.models, ['gpt-4o', 'o3-mini']);
        expect(loaded.customModels, [
          const CustomLlmModel(
            id: 'gpt-4o',
            contextLimit: 128000,
            outputLimit: 8192,
            toolCall: true,
            reasoning: true,
            attachment: false,
          ),
          const CustomLlmModel(
            id: 'o3-mini',
            contextLimit: 128000,
            outputLimit: 8192,
            toolCall: true,
            reasoning: true,
            attachment: false,
          ),
        ]);
      },
    );

    test('synthesizes defaultModel when missing from models_json', () async {
      await db
          .into(db.llmProviders)
          .insert(
            LlmProvidersCompanion.insert(
              id: 'legacy-default-only',
              name: 'LegacyDefault',
              type: AssistantProviderType.openaiCompletions.id,
              baseUrl: 'https://example.com/v1',
              defaultModel: 'llama3',
              createdAt: dbTime(DateTime.utc(2026)),
              sortOrder: 0,
              presetId: const Value(''),
              modelsJson: const Value('[]'),
              toolCall: const Value(0),
              reasoning: const Value(0),
              attachment: const Value(1),
            ),
          );

      final loaded = await repo.getProvider('legacy-default-only');
      expect(loaded!.models, ['llama3']);
      expect(loaded.customModels, [
        const CustomLlmModel(
          id: 'llama3',
          contextLimit: 128000,
          outputLimit: 8192,
          toolCall: false,
          reasoning: false,
          attachment: true,
        ),
      ]);
    });

    test(
      'persists customModels JSON and syncs row flags from default model',
      () async {
        final provider = LlmProvider.create(
          name: 'Custom',
          type: .openaiCompletions,
          baseUrl: 'https://example.com/v1',
          defaultModel: 'reasoner',
          sortOrder: 0,
          customModels: const [
            CustomLlmModel(
              id: 'fast',
              name: 'Fast',
              contextLimit: 64000,
              outputLimit: 4096,
              toolCall: true,
              reasoning: false,
              attachment: false,
            ),
            CustomLlmModel(
              id: 'reasoner',
              name: 'Reasoner',
              contextLimit: 200000,
              outputLimit: 32768,
              toolCall: false,
              reasoning: true,
              attachment: true,
            ),
          ],
        );
        await repo.upsertProvider(provider);

        final row = await (db.select(
          db.llmProviders,
        )..where((p) => p.id.equals(provider.id))).getSingle();
        expect(row.toolCall, 0);
        expect(row.reasoning, 1);
        expect(row.attachment, 1);
        final decoded = jsonDecode(row.modelsJson) as List;
        expect(decoded.first, isA<Map>());

        final reloaded = await repo.getProvider(provider.id);
        expect(reloaded!.customModels, provider.customModels);
        expect(reloaded.models, ['fast', 'reasoner']);
      },
    );

    test('preset providers keep plain string list models_json', () async {
      final preset = LlmProvider.create(
        name: 'OpenAI',
        type: .openaiResponses,
        baseUrl: 'https://api.openai.com/v1',
        defaultModel: 'gpt-4o',
        presetId: 'openai',
        models: const ['gpt-4o', 'o3'],
        sortOrder: 0,
      );
      await repo.upsertProvider(preset);

      final row = await (db.select(
        db.llmProviders,
      )..where((p) => p.id.equals(preset.id))).getSingle();
      expect(jsonDecode(row.modelsJson), ['gpt-4o', 'o3']);

      final reloaded = await repo.getProvider(preset.id);
      expect(reloaded!.models, ['gpt-4o', 'o3']);
      expect(reloaded.customModels, isEmpty);
    });
  });

  group('ModelResolver & CloudAssistant per-model runtime wiring', () {
    test('default budget and maxTokens cap constants updated', () {
      expect(assistantDefaultContextBudget, 128000);
      expect(assistantMaxTokensCap, 65536);
      expect(maxTokensFor(65536), 65536);
      expect(maxTokensFor(100000), 65536);
    });

    test(
      'optionsFor, describe, and reply honor per-model limits and flags',
      () async {
        final provider = LlmProvider.create(
          name: 'My Proxy',
          type: .openaiCompletions,
          baseUrl: 'https://proxy.example/v1',
          defaultModel: 'fast',
          sortOrder: 0,
          toolCall: false,
          reasoning: false,
          attachment: false,
          customModels: const [
            CustomLlmModel(
              id: 'fast',
              name: 'Fast Chat',
              contextLimit: 64000,
              outputLimit: 4096,
              toolCall: true,
              reasoning: false,
              attachment: false,
            ),
            CustomLlmModel(
              id: 'deep',
              name: 'Deep Thinker',
              contextLimit: 256000,
              outputLimit: 32768,
              toolCall: false,
              reasoning: true,
              attachment: true,
            ),
          ],
        );
        await repo.upsertProvider(provider);
        await repo.setKey(provider.id, 'sk-test');

        final presets = _Presets();
        final resolver = ModelResolver(presets);
        final options = resolver.optionsFor(provider);
        expect(options.map((o) => o.id), ['fast', 'deep']);
        expect(options.map((o) => o.label), ['Fast Chat', 'Deep Thinker']);
        expect(options[0].levels, isEmpty);
        expect(options[1].levels, customReasoningLevels);

        final service = _CapturingService();
        final cloud = CloudAssistant(service, repo, presets);

        final fastDesc = cloud.describe(provider, 'fast');
        expect(fastDesc.contextLimit, 64000);
        expect(fastDesc.tools, isTrue);
        expect(fastDesc.images, isFalse);
        expect(fastDesc.levels, isEmpty);

        final deepDesc = cloud.describe(provider, 'deep');
        expect(deepDesc.contextLimit, 256000);
        expect(deepDesc.tools, isFalse);
        expect(deepDesc.images, isTrue);
        expect(deepDesc.levels, customReasoningLevels);

        final fallbackDesc = cloud.describe(provider, 'unlisted');
        expect(fallbackDesc.contextLimit, 128000);
        expect(fallbackDesc.tools, isFalse);
        expect(fallbackDesc.images, isFalse);
        expect(fallbackDesc.levels, isEmpty);

        await cloud
            .reply(
              AssistantTurnRequest(
                provider: provider,
                model: 'deep',
                history: const [],
                mode: .confirm,
                tools: false,
                memory: false,
                notes: '',
                factCount: 0,
                semanticSearch: false,
                level: 'high',
                toolGate: (_, _, _) async => true,
                control: AssistantTurnControl(),
              ),
            )
            .drain<void>();
        expect(service.requests, hasLength(1));
        expect(service.requests.single.maxTokens, 32768);
        expect(
          service.requests.single.reasoning.mode,
          AssistantReasoningMode.effort,
        );
        expect(service.requests.single.reasoning.effort, 'high');

        await cloud
            .reply(
              AssistantTurnRequest(
                provider: provider,
                model: 'unlisted',
                history: const [],
                mode: .confirm,
                tools: false,
                memory: false,
                notes: '',
                factCount: 0,
                semanticSearch: false,
                level: null,
                toolGate: (_, _, _) async => true,
                control: AssistantTurnControl(),
              ),
            )
            .drain<void>();
        expect(service.requests, hasLength(2));
        expect(service.requests.last.maxTokens, 8192);
        expect(
          service.requests.last.reasoning.mode,
          AssistantReasoningMode.off,
        );
      },
    );
  });

  group('ProviderEditController prefill and custom model CRUD', () {
    test('prefills from cached models.dev by exact or suffix match and falls back to defaults', () async {
      final presets = _Presets(const [
        LlmProviderPreset(
          id: 'openai',
          name: 'OpenAI',
          models: [
            LlmModelPreset(
              id: 'gpt-4o',
              name: 'GPT-4o',
              protocol: .openaiResponses,
              baseUrl: 'https://api.openai.com/v1',
              contextLimit: 128000,
              outputLimit: 16384,
              toolCall: true,
              reasoning: false,
              inputModalities: ['text', 'image'],
            ),
          ],
        ),
        LlmProviderPreset(
          id: 'deepseek',
          name: 'DeepSeek',
          models: [
            LlmModelPreset(
              id: 'deepseek/deepseek-r1',
              name: 'DeepSeek R1',
              protocol: .openaiCompletions,
              baseUrl: 'https://api.deepseek.com',
              contextLimit: 64000,
              outputLimit: 8192,
              toolCall: false,
              reasoning: true,
              inputModalities: ['text'],
            ),
          ],
        ),
      ]);

      final editor = ProviderEditController(repo, presets);
      addTearDown(editor.dispose);
      await editor.load();

      // Exact match
      final exact = editor.prefillModel('gpt-4o');
      expect(exact.contextLimit, 128000);
      expect(exact.outputLimit, 16384);
      expect(exact.toolCall, isTrue);
      expect(exact.reasoning, isFalse);
      expect(exact.attachment, isTrue);

      // Suffix match (proxy prefix -> bare catalog id)
      final suffix1 = editor.prefillModel('openrouter/gpt-4o');
      expect(suffix1.outputLimit, 16384);
      expect(suffix1.attachment, isTrue);

      // Suffix match (bare id -> catalog provider/id)
      final suffix2 = editor.prefillModel('deepseek-r1');
      expect(suffix2.contextLimit, 64000);
      expect(suffix2.toolCall, isFalse);
      expect(suffix2.reasoning, isTrue);

      // Unmatched defaults
      final unknown = editor.prefillModel('local-custom-7b');
      expect(unknown.contextLimit, 128000);
      expect(unknown.outputLimit, 8192);
      expect(unknown.toolCall, isTrue);
      expect(unknown.reasoning, isFalse);
      expect(unknown.attachment, isFalse);

      // Edit existing model and fetch new models without overwriting existing
      editor.saveCustomModel(
        const CustomLlmModel(
          id: 'gpt-4o',
          name: 'My GPT-4o',
          contextLimit: 200000,
          outputLimit: 32768,
          toolCall: true,
          reasoning: true,
          attachment: true,
        ),
      );
      final count = await editor.fetchModels(
        _Catalog(['gpt-4o', 'deepseek-r1', 'unknown-v1']),
        apiKey: 'k',
        baseUrl: 'https://example.com',
      );
      expect(count, 3);
      expect(editor.customModels.map((m) => m.id), [
        'gpt-4o',
        'deepseek-r1',
        'unknown-v1',
      ]);
      // Existing customized entry preserved
      expect(editor.customModels.first.name, 'My GPT-4o');
      expect(editor.customModels.first.contextLimit, 200000);
      // Newly fetched matched entry prefilled
      expect(editor.customModels[1].reasoning, isTrue);
      expect(editor.customModels[1].contextLimit, 64000);
      // Newly fetched unmatched entry defaulted
      expect(editor.customModels[2].contextLimit, 128000);
      expect(editor.customModels[2].outputLimit, 8192);

      // Renaming default model updates defaultModel
      editor.saveCustomModel(
        editor.customModels.first.copyWith(id: 'gpt-4o-renamed'),
        previousId: 'gpt-4o',
      );
      expect(editor.defaultModel, 'gpt-4o-renamed');

      // Deleting default model shifts default to first remaining model
      editor.removeCustomModel('gpt-4o-renamed');
      expect(editor.defaultModel, 'deepseek-r1');

      // Saving reconciles assistantLastModelId when previously selected custom model was removed
      await editor.save(
        name: 'Custom Proxy',
        baseUrl: 'https://example.com',
        apiKey: 'k',
      );
      final savedProvider = (await repo.getAllProviders()).single;
      MoodiaryKVs.assistantLastProviderId.set(savedProvider.id);
      MoodiaryKVs.assistantLastModelId.set('deepseek-r1');

      final editSaved = ProviderEditController(
        repo,
        presets,
        id: savedProvider.id,
      );
      addTearDown(editSaved.dispose);
      await editSaved.load();
      editSaved.removeCustomModel('deepseek-r1');
      await editSaved.save(
        name: 'Custom Proxy',
        baseUrl: 'https://example.com',
        apiKey: '',
      );
      expect(MoodiaryKVs.assistantLastModelId.get(), 'unknown-v1');
    });

    test('LlmPresetRepository.cachedPresets memoizes decoded list until cache string changes', () {
      final presetRepo = LlmPresetRepository(_UnusedHttp());
      expect(presetRepo.cachedPresets(), isEmpty);

      final raw1 = jsonEncode([
        const LlmProviderPreset(
          id: 'openai',
          name: 'OpenAI',
          models: [
            LlmModelPreset(
              id: 'gpt-4o',
              name: 'GPT-4o',
              protocol: .openaiCompletions,
              baseUrl: 'https://api.openai.com/v1',
              contextLimit: 128000,
              outputLimit: 16384,
            ),
          ],
        ).toJson(),
      ]);
      MoodiaryKVs.llmPresetCache.set(raw1);

      final first = presetRepo.cachedPresets();
      final second = presetRepo.cachedPresets();
      expect(identical(first, second), isTrue);
      expect(first.single.id, 'openai');

      final raw2 = jsonEncode([
        const LlmProviderPreset(
          id: 'deepseek',
          name: 'DeepSeek',
          models: [],
        ).toJson(),
      ]);
      MoodiaryKVs.llmPresetCache.set(raw2);
      final third = presetRepo.cachedPresets();
      expect(identical(first, third), isFalse);
      expect(third.single.id, 'deepseek');

      MoodiaryKVs.llmPresetCache.set('');
      expect(presetRepo.cachedPresets(), isEmpty);
    });
  });
}
