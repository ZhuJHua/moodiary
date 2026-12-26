import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/data/assistant_tools.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';

import '../support.dart';

class _Semantic extends Fake implements SemanticSearch {
  @override
  Future<({bool usable, bool complete})> coverage() async =>
      (usable: true, complete: true);

  @override
  Future<RankedDiaries?> rank(
    DiarySearchQuery query, {
    bool meaningOnly = false,
    int fillTo = 0,
  }) async => RankedDiaries(
    [
      for (final diary in await query.diaries.getDiariesByIds([
        'shared',
        'meaning',
      ]))
        DiarySearchHit(
          diary: diary,
          excerpt: diary.contentText,
          keyword: diary.id == 'shared',
          similarity: .75,
        ),
    ],
    2,
    false,
  );
}

void main() {
  late MoodiaryDatabase db;
  late AssistantToolContext context;
  late DiaryRepository repo;
  setUp(() {
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    repo = DiaryRepository(db);
    context = testToolContext(db, semantic: _Semantic());
  });
  Diary diary(String id, String text, int day) => Diary.create(
    content: text,
    contentText: text,
    imageName: const [],
    audioName: const [],
    videoName: const [],
    type: .markdown,
  ).copyWith(id: id, time: DateTime.utc(2026, 1, day));
  Future<Map<String, dynamic>> search(Map<String, dynamic> args) async =>
      (jsonDecode(
        await AssistantToolRegistry.byId('search_diaries')!.run(args, context),
      ) as Map).cast<String, dynamic>();

  test('assistant passes semantic retrieval to shared search', () async {
    await repo.insertDiaries([
      diary('shared', 'Orchard', 1),
      diary('meaning', 'Spring', 2),
    ]);
    final out = await search({'query': 'Orchard', 'limit': 4});
    expect(out['total'], 2);
    final hits = (out['hits'] as List).cast<Map>();
    expect(
      {for (final hit in hits) hit['id']: hit['via']},
      {'shared': 'keyword+meaning', 'meaning': 'meaning'},
    );
    expect(hits.first['similarity'], .75);
  });
}
