import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_models/moodiary_models.dart';

class _Repository implements MoodInsightsRepository {
  List<MoodInsightEntry> rows = [];
  int loads = 0;
  @override
  Future<List<MoodInsightEntry>> entries(DateTime start, DateTime end) async {
    loads++;
    return rows
        .where((e) => !e.time.isBefore(start) && e.time.isBefore(end))
        .toList();
  }

  @override
  Future<DateTime?> earliestEntry() async => rows.isEmpty
      ? null
      : rows.map((e) => e.time).reduce((a, b) => a.isBefore(b) ? a : b);

  @override
  Future<List<MoodInsightEntry>> allVisibleEntries() async => rows;

  @override
  Future<bool> hasRecordedMood() async => rows.any((e) => e.mood != null);
}

class _Diaries implements DiaryRepository {
  final events = StreamController<DiaryEvent>.broadcast(sync: true);
  @override
  Stream<DiaryEvent> get diaryEvents => events.stream;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Repository repository;
  late _Diaries diaries;
  late ProviderContainer container;
  setUp(() {
    repository = _Repository();
    diaries = _Diaries();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        moodInsightsRepositoryProvider.overrideWithValue(repository),
        diaryRepositoryProvider.overrideWithValue(diaries),
      ],
    );
  });
  tearDown(() async {
    await diaries.events.close();
  });

  test('card has day-weighted month mean, full previous-month delta and rolling seven days', () async {
    final today = moodDayKey(DateTime.now());
    final previous = DateTime(today.year, today.month, 0);
    repository.rows = [
      MoodInsightEntry(id: 'a', time: today, mood: .good),
      MoodInsightEntry(id: 'b', time: today, mood: .great),
      MoodInsightEntry(id: 'old', time: previous, mood: .awful),
    ];
    container.listen(moodInsightsControllerProvider, (_, _) {});
    final result = await container.read(moodInsightsControllerProvider.future);
    expect(result.month.average, 4.5);
    expect(result.month.recordedDays, 1);
    expect(result.delta, 3.5);
    expect(result.hasRecordedMood, isTrue);
    expect(result.lastSevenDays.length, 7);
    expect(result.lastSevenDays.last!.level, DiaryMood.great);
    expect(result.today, today);
  });

  test('events mark stale; refresh on return updates once and preserves ever-recorded flag', () async {
    final today = moodDayKey(DateTime.now());
    final historical = DateTime(today.year - 2);
    repository.rows = [
      MoodInsightEntry(id: 'old', time: historical, mood: .good),
    ];
    container.listen(moodInsightsControllerProvider, (_, _) {});
    final initial = await container.read(moodInsightsControllerProvider.future);
    expect(initial.month.average, isNull);
    expect(initial.hasRecordedMood, isTrue);
    final notifier = container.read(moodInsightsControllerProvider.notifier);
    await notifier.refreshIfStale();
    expect(repository.loads, 1);
    repository.rows.add(MoodInsightEntry(id: 'new', time: today, mood: .great));
    diaries.events.add(const DiaryEvent.deleted('old'));
    expect(repository.loads, 1);
    await notifier.refreshIfStale();
    expect(repository.loads, 2);
    expect(
      container.read(moodInsightsControllerProvider).requireValue.month.average,
      5,
    );
    await notifier.refreshIfStale();
    expect(repository.loads, 2);
  });

  test('MoodInsightsCardData supports value equality and copyWith', () {
    final day = MoodInsightDay([
      MoodInsightEntry(id: 'a', time: DateTime(2026, 4, 10), mood: .good),
    ]);
    final summary = MoodInsightsSummary(
      days: {DateTime(2026, 4, 10): day},
      average: 4,
      entryCount: 1,
      recordedDays: 1,
      longestGoodStreak: 1,
      distribution: const {DiaryMood.good: 1},
    );
    final a = MoodInsightsCardData(
      month: summary,
      delta: 0.5,
      lastSevenDays: [null, day],
      hasRecordedMood: true,
      today: DateTime(2026, 4, 10),
    );
    final b = MoodInsightsCardData(
      month: summary,
      delta: 0.5,
      lastSevenDays: [null, day],
      hasRecordedMood: true,
      today: DateTime(2026, 4, 10),
    );

    expect(a, equals(b));
    expect(a.hashCode, equals(b.hashCode));
    expect(a, isNot(equals(a.copyWith(delta: null))));
    expect(a, isNot(equals(a.copyWith(hasRecordedMood: false))));
    expect(a, isNot(equals(a.copyWith(lastSevenDays: [day, null]))));
    expect(a, isNot(equals(a.copyWith(today: DateTime(2026, 4, 11)))));
  });
}
