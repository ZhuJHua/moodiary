import 'package:json_schema_builder/json_schema_builder.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_tools/moodiary_tools.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'memory_repository.dart';

part 'assistant_tool_definitions.g.dart';

@Riverpod(keepAlive: true)
MemoryRepository memoryRepository(Ref ref) =>
    MemoryRepository(ref.watch(moodiaryDatabaseProvider));

final List<ToolDef> assistantToolDefinitions = List.unmodifiable([
  ...toolsFor(ToolSurface.assistant),
  ...assistantOnlyTools,
]);

class AssistantToolContext extends ToolContext {
  AssistantToolContext({
    required super.diaries,
    required super.categories,
    required super.tags,
    required super.insights,
    required super.semantic,
    required super.heifDecoder,
    required this.memory,
    super.bodyChars,
  }) : super(surface: ToolSurface.assistant);
  final MemoryRepository memory;
}

AssistantToolContext assistantToolContext(Ref ref, {int? bodyChars}) =>
    AssistantToolContext(
      diaries: ref.read(diaryRepositoryProvider),
      categories: ref.read(categoryRepositoryProvider),
      tags: ref.read(tagRepositoryProvider),
      insights: ref.read(moodInsightsRepositoryProvider),
      memory: ref.read(memoryRepositoryProvider),
      semantic: ref.read(semanticSearchProvider),
      heifDecoder: ref.read(heifDecoderProvider),
      bodyChars: bodyChars,
    );

final List<ToolDef> assistantOnlyTools = [
  ToolDef<Map<String, Object?>>(
    name: 'recall_memory',
    title: 'Recall memory',
    surfaces: const {ToolSurface.assistant},
    effect: ToolEffect.read,
    idempotent: true,
    description:
        'Look up facts saved in earlier conversations. Omit query for the most '
        'recent ones.',
    input: objectSchema(
      {'query': nullableStringOutputSchema},
      optional: ['query'],
    ),
    output: _recallMemoryOutput,
    parse: (raw) => raw,
    run: (raw, context) async {
      final repo = (context as AssistantToolContext).memory;
      final query = (raw['query'] as String? ?? '').trim();
      final hits = query.isEmpty
          ? await repo.getRecent(_recallLimit)
          : await repo.search(query, limit: _recallLimit);
      return ToolResult({
        'facts': [
          for (final fact in hits)
            {'id': fact.id, 'category': fact.category, 'text': fact.text},
        ],
        'total': await repo.count(),
      });
    },
  ),
  ToolDef(
    name: 'remember_fact',
    title: 'Remember facts',
    surfaces: const {ToolSurface.assistant},
    effect: ToolEffect.write,
    idempotent: true,
    description: 'Save facts about the user. Pass an id to revise one.',
    input: batchItemsSchema(
      objectSchema(
        {
          'id': nullableStringOutputSchema,
          'text': stringOutputSchema,
          'category': S.combined(
            type: [JsonType.string, JsonType.nil],
            description: 'preference, theme, goal or fact.',
          ),
          'source': S.combined(
            type: [JsonType.string, JsonType.nil],
            description: 'user_said or user_asked.',
          ),
        },
        optional: ['id', 'category', 'source'],
      ),
    ),
    output: _factBatchOutput,
    parse: toolBatchItems,
    run: (items, context) => runToolBatch(
      items,
      (item) => _rememberFact(item, (context as AssistantToolContext).memory),
    ),
  ),
  ToolDef(
    name: 'forget_fact',
    title: 'Forget facts',
    surfaces: const {ToolSurface.assistant},
    effect: ToolEffect.destructive,
    idempotent: true,
    description: 'Permanently delete saved facts by id.',
    input: objectSchema({'ids': toolIdsSchema(stringOutputSchema)}),
    output: _factBatchOutput,
    parse: toolBatchIds,
    run: (items, context) => runToolBatch(items, (item) async {
      final id = item['id']! as String;
      if (!await (context as AssistantToolContext).memory.delete(id)) {
        throw ToolFailure('no memory with id=$id');
      }
      return ToolResult({'id': id});
    }),
  ),
];

final _factBatchOutput = batchOutputSchema(
  objectSchema(
    {
      'id': stringOutputSchema,
      'text': stringOutputSchema,
      'category': stringOutputSchema,
      'duplicate': S.boolean(),
    },
    optional: ['id', 'text', 'category', 'duplicate'],
  ),
);

Future<ToolResult> _rememberFact(
  Map<String, Object?> raw,
  MemoryRepository repo,
) async {
  final text = (raw['text']! as String).trim();
  if (text.isEmpty) throw const ToolFailure('the fact cannot be empty');
  final rawCategory = (raw['category'] as String? ?? 'fact').trim();
  final category =
      const {'preference', 'theme', 'goal', 'fact'}.contains(rawCategory)
      ? rawCategory
      : 'fact';
  final id = (raw['id'] as String? ?? '').trim();
  if (id.isNotEmpty) {
    final current = await repo.get(id);
    if (current == null) throw ToolFailure('no memory with id=$id');
    await repo.put(
      current.copyWith(text: text, category: category, updatedAt: .timestamp()),
    );
    return ToolResult({'id': id, 'text': text, 'category': category});
  }
  final duplicate = await repo.findDuplicate(category, text);
  if (duplicate != null) {
    await repo.touch(duplicate.id);
    return ToolResult({
      'id': duplicate.id,
      'text': duplicate.text,
      'category': category,
      'duplicate': true,
    });
  }
  final source = (raw['source'] as String?)?.trim();
  final fact = MemoryEntry.create(
    category: category,
    text: text,
    source: const {'user_said', 'user_asked'}.contains(source)
        ? source
        : 'user_said',
  );
  await repo.put(fact);
  return ToolResult({'id': fact.id, 'text': text, 'category': category});
}

final _recallMemoryOutput = objectSchema({
  'facts': S.list(
    items: objectSchema({
      'id': stringOutputSchema,
      'category': stringOutputSchema,
      'text': stringOutputSchema,
    }),
  ),
  'total': S.integer(),
});

const _recallLimit = 8;
