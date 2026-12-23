import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';

import 'mood_insights_data.dart';

class MoodPeriodController extends ChangeNotifier {
  MoodPeriodController(
    this.repository,
    Stream<DiaryEvent> events,
    this._firstWeekday,
  ) {
    _subscription = events.listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 200), refresh);
    });
  }

  final MoodInsightsRepository repository;
  late final StreamSubscription<DiaryEvent> _subscription;
  Timer? _debounce;
  DateTime _anchor = moodDayKey(clock.now());
  MoodInsightsScope _scope = .month;
  int _firstWeekday;
  late Future<MoodInsightsData> _future = _load();

  DateTime get anchor => _anchor;
  MoodInsightsScope get scope => _scope;
  ({DateTime start, DateTime end}) get bounds =>
      moodPeriodBounds(anchor, scope, _firstWeekday);
  Future<MoodInsightsData> get future => _future;

  void jump(DateTime date, [MoodInsightsScope? target]) {
    _anchor = date;
    _scope = target ?? scope;
    refresh();
  }

  int get firstWeekday => _firstWeekday;
  set firstWeekday(int value) {
    if (_firstWeekday == value) return;
    _firstWeekday = value;
    refresh();
  }

  Future<MoodInsightsData> _load() =>
      MoodInsightsData.load(repository, anchor, scope, _firstWeekday);

  void refresh() {
    _future = _load();
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
