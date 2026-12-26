import 'dart:async';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_local_ai/src/local_ai_startup.dart';
import 'package:moodiary_local_ai/src/models/inference.dart';
import 'package:moodiary_local_ai/src/models/inference_request.dart';
import 'package:moodiary_local_ai/src/models/model_store.dart';
import 'package:moodiary_local_ai/src/search/semantic_providers.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:sqlite3_vec/sqlite3_vec.dart';

class _Embedder extends Fake implements SemanticEmbedder {
  final started = Completer<void>();
  final stopped = Completer<void>();

  @override
  String get modelId => 'fake';
  @override
  int get dim => 2;

  @override
  Future<List<Float32List>> embedPassages(
    List<String> texts, {
    InferenceRequest? request,
  }) async {
    request!.bind(stopped.complete);
    started.complete();
    await stopped.future;
    throw InferenceCancelled();
  }
}

final _port = StateProvider((_) => MlPort.unavailable);

void main() {
  setUpAll(loadSqliteVec);

  test('install starts backfill and delete cancels indexing', () async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        moodiaryDatabaseProvider.overrideWithValue(db),
        mlPortProvider.overrideWith((ref) => ref.watch(_port)),
      ],
    );
    final ref = container.read(Provider<Ref>((ref) => ref));
    final repo = ref.read(diaryRepositoryProvider);
    await repo.insertADiary(
      Diary.empty(type: .markdown).copyWith(content: 'fiction'),
    );
    localAiStartupContribution.onMaintenance!(ref);
    expect(ref.read(embedIndexServiceProvider), isNull);
    final embedder = _Embedder();
    container.read(_port.notifier).state = MlPort(embedder: embedder);
    await container.pump();
    await embedder.started.future.timeout(const Duration(seconds: 3));
    container.read(_port.notifier).state = MlPort.unavailable;
    await container.pump();
    expect(embedder.stopped.isCompleted, isTrue);
    expect(ref.read(embedIndexServiceProvider), isNull);
    expect(await db.select(db.diaryChunks).get(), isEmpty);
  });
}
