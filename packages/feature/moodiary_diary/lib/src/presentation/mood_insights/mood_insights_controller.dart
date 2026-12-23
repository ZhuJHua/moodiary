import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'mood_insights_controller.freezed.dart';
part 'mood_insights_controller.g.dart';

@freezed
abstract class MoodInsightsCardData with _$MoodInsightsCardData {
  const factory MoodInsightsCardData({
    required MoodInsightsSummary month,
    required double? delta,
    required List<MoodInsightDay?> lastSevenDays,
    required bool hasRecordedMood,
    required DateTime today,
  }) = _MoodInsightsCardData;
}

@riverpod
class MoodInsightsController extends _$MoodInsightsController {
  bool _stale = false;
  DateTime? _loadedDay;
  late MoodInsightsRepository _repository;

  @override
  Future<MoodInsightsCardData> build() async {
    _repository = ref.watch(moodInsightsRepositoryProvider);
    final operationRef = ref;
    final sub = ref
        .watch(diaryRepositoryProvider)
        .diaryEvents
        .listen((_) => _stale = true);
    ref.onDispose(sub.cancel);
    _stale = false;
    try {
      return await _compute();
    } catch (e, s) {
      if (operationRef.mounted) _stale = true;
      logger.e('Mood card load failed', error: e, stackTrace: s);
      rethrow;
    }
  }

  Future<void> refreshIfStale() async {
    final operationRef = ref;
    if (!_stale && _loadedDay == moodDayKey(DateTime.now())) return;
    _stale = false;
    try {
      final data = await _compute();
      if (operationRef.mounted) state = AsyncData(data);
    } catch (e, s) {
      if (!operationRef.mounted) return;
      _stale = true;
      logger.e('Mood card refresh failed', error: e, stackTrace: s);
      state = AsyncError(e, s);
    }
  }

  Future<MoodInsightsCardData> _compute() async {
    final today = moodDayKey(DateTime.now());
    _loadedDay = today;
    final start = DateTime(today.year, today.month);
    final previousStart = DateTime(today.year, today.month - 1);
    final rows = await _repository.entries(
      previousStart,
      moodDayOffset(today, 1),
    );
    final current = summarizeMood(
      rows.where((e) => !moodDayKey(e.time).isBefore(start)),
    );
    final previous = summarizeMood(
      rows.where((e) => moodDayKey(e.time).isBefore(start)),
    );
    final days = moodDays(rows);
    return MoodInsightsCardData(
      month: current,
      delta: moodPeriodDelta(current, previous),
      lastSevenDays: [
        for (var i = -6; i <= 0; i++) days[moodDayOffset(today, i)],
      ],
      hasRecordedMood: await _repository.hasRecordedMood(),
      today: today,
    );
  }
}
