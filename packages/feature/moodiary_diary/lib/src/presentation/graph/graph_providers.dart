import 'dart:async';

import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'graph_providers.g.dart';

@riverpod
Future<DiaryGraphData> diaryGraph(Ref ref) =>
    _watchGraphRepository(ref).buildLinkGraph();

@riverpod
Future<DiaryGraphData> diaryEgoGraph(Ref ref, {required String diaryId}) =>
    _watchGraphRepository(ref).buildEgoGraph(diaryId);

DiaryRepository _watchGraphRepository(Ref ref) {
  final repo = ref.watch(diaryRepositoryProvider);
  Timer? debounce;
  final sub = repo.diaryEvents.listen((_) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 400), ref.invalidateSelf);
  });
  ref.onDispose(() {
    debounce?.cancel();
    sub.cancel();
  });
  return repo;
}
