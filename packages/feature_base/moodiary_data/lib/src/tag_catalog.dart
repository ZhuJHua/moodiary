import 'dart:async';

import 'package:moodiary_models/moodiary_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'data_providers.dart';
import 'tag_repository.dart';

part 'tag_catalog.g.dart';

@riverpod
Future<Map<String, Tag>> tagsById(Ref ref) async {
  final repo = ref.watch(tagRepositoryProvider);
  Timer? timer;
  final sub = repo.tagEvents.listen((event) {
    timer?.cancel();
    if (event.fromSync) {
      timer = Timer(const Duration(milliseconds: 200), ref.invalidateSelf);
    } else {
      ref.invalidateSelf();
    }
  });
  ref.onDispose(() {
    timer?.cancel();
    sub.cancel();
  });
  return {
    for (final tag in await repo.getAllTags(includeDeleted: true)) tag.id: tag,
  };
}

@riverpod
Future<({Map<String, Tag> byId, List<TagUsage> usage})> tagCatalog(
  Ref ref,
) async {
  final repo = ref.watch(tagRepositoryProvider);
  Timer? timer;
  void invalidate(Object _) {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 200), ref.invalidateSelf);
  }

  final diaries = ref
      .watch(diaryRepositoryProvider)
      .diaryEvents
      .listen(invalidate);
  ref.onDispose(() {
    timer?.cancel();
    diaries.cancel();
  });
  final byIdFuture = ref.watch(tagsByIdProvider.future);
  final usageFuture = repo.getTagUsage();
  await Future.wait<Object?>([byIdFuture, usageFuture]);
  return (byId: await byIdFuture, usage: await usageFuture);
}

List<({String id, String name})> resolveTagNames(
  List<String> tagIds,
  Map<String, Tag> byId,
) {
  final seen = <String>{};
  return [
    for (final id in tagIds)
      if (byId[id] case Tag(:final name, deleted: false) when seen.add(name))
        (id: id, name: name),
  ];
}

Iterable<String> tagIdsWithName(
  List<String> tagIds,
  Map<String, Tag> byId,
  String name,
) => tagIds.where((id) {
  final tag = byId[id];
  return tag != null && !tag.deleted && tag.name == name;
});
