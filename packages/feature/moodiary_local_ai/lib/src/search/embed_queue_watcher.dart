import 'dart:async';

import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';

import 'embed_index_service.dart';

class EmbedQueueWatcher {
  EmbedQueueWatcher(
    this._diaries,
    this._index,
    this._openDiaries, {
    this.categories,
    this.tags,
  });

  final DiaryRepository _diaries;
  final EmbedIndexService _index;
  final OpenDiaryRegistry _openDiaries;
  final CategoryRepository? categories;
  final TagRepository? tags;

  static const Duration _debounce = Duration(seconds: 10);

  StreamSubscription<DiaryEvent>? _sub;
  StreamSubscription<String>? _editingEndedSub;
  StreamSubscription<CategoryEvent>? _categorySub;
  StreamSubscription<TagEvent>? _tagSub;
  Timer? _timer;

  void start() {
    if (!_index.enabled) return;
    _sub ??= _diaries.diaryEvents.listen((_) => _scheduleDrain());
    _editingEndedSub ??= _openDiaries.editingEnded.listen(
      (_) => _scheduleDrain(),
    );
    _categorySub ??= categories?.categoryEvents.listen((_) => _scheduleDrain());
    _tagSub ??= tags?.tagEvents.listen((_) => _scheduleDrain());
  }

  void _scheduleDrain() {
    _timer?.cancel();
    _timer = Timer(_debounce, () => unawaited(_index.drain()));
  }

  Future<void> dispose() async {
    _timer?.cancel();
    _timer = null;
    final subCancelled = _sub?.cancel();
    _sub = null;
    final editingEndedSubCancelled = _editingEndedSub?.cancel();
    _editingEndedSub = null;
    final categorySubCancelled = _categorySub?.cancel();
    _categorySub = null;
    final tagSubCancelled = _tagSub?.cancel();
    _tagSub = null;
    await subCancelled;
    await editingEndedSubCancelled;
    await categorySubCancelled;
    await tagSubCancelled;
  }
}
