import 'dart:async';

import 'package:moodiary_data/moodiary_data.dart';

import 'embed_index_service.dart';

class EmbedQueueWatcher {
  EmbedQueueWatcher(
    this._diaries,
    this._index,
    this._openDiaries, {
    required this._categories,
    required this._tags,
  });

  final DiaryRepository _diaries;
  final EmbedIndexService _index;
  final OpenDiaryRegistry _openDiaries;
  final CategoryRepository _categories;
  final TagRepository _tags;

  static const Duration _debounce = Duration(seconds: 10);

  List<StreamSubscription<Object>> _subs = const [];
  Timer? _timer;

  void start() {
    if (!_index.enabled || _subs.isNotEmpty) return;
    _subs = [
      for (final Stream<Object> changes in [
        _diaries.diaryEvents,
        _openDiaries.editingEnded,
        _categories.categoryEvents,
        _tags.tagEvents,
      ])
        changes.listen((_) => _scheduleDrain()),
    ];
  }

  void _scheduleDrain() {
    _timer?.cancel();
    _timer = Timer(_debounce, () => unawaited(_index.drain()));
  }

  Future<void> dispose() async {
    _timer?.cancel();
    _timer = null;
    final subs = _subs;
    _subs = const [];
    await Future.wait([for (final sub in subs) sub.cancel()]);
  }
}
