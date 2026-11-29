import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'dashboard_controller.g.dart';

@riverpod
class DashboardController extends _$DashboardController {
  late TagRepository _tags;
  bool _stale = false;

  @override
  Future<DashboardStats> build() async {
    _tags = ref.watch(tagRepositoryProvider);
    final diarySub = ref
        .watch(diaryRepositoryProvider)
        .diaryEvents
        .listen(_markStale);
    final catSub = ref
        .watch(categoryRepositoryProvider)
        .categoryEvents
        .listen(_markStale);
    ref.onDispose(diarySub.cancel);
    ref.onDispose(catSub.cancel);
    final tags = _tags.tagEvents.listen(_markStale);
    ref.onDispose(tags.cancel);

    _stale = false;
    return _compute();
  }

  void _markStale(void _) => _stale = true;

  Future<void> refreshIfStale() async {
    final operationRef = ref;
    if (!_stale) return;
    _stale = false;
    final stats = await _compute();
    if (!operationRef.mounted) return;
    state = AsyncData(stats);
  }

  Future<DashboardStats> _compute() async {
    final (diaries, cats, tags) = await (
      ref.read(diaryRepositoryProvider).getAllDiaries(),
      ref.read(categoryRepositoryProvider).getAllCategories(),
      _tags.getTagUsage(),
    ).wait;

    final visible = diaries.where((d) => d.show).toList(growable: false);
    final byDay = _aggregateByDay(visible);

    return DashboardStats(
      journalDays: _journalDays(byDay.keys),
      diaryCount: visible.length,
      wordCount: byDay.values.fold(0, (a, day) => a + day.words),
      categoryCount: cats.length,
      streakDays: _streakDays(byDay.keys),
      thisMonthCount: _thisMonthCount(visible),
      tagCount: tags.where((t) => t.count > 0).length,
      byDay: byDay,
      lastYearCount: _lastYearCount(byDay),
    );
  }

  int _journalDays(Iterable<DateTime> writingDays) {
    if (writingDays.isEmpty) return 0;
    final first = writingDays.reduce((a, b) => a.isBefore(b) ? a : b);
    final now = DateTime.now();
    final diff = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
    return diff < 0 ? 1 : diff + 1;
  }

  Map<DateTime, DayWriting> _aggregateByDay(List<Diary> diaries) {
    final grouped = <DateTime, List<Diary>>{};
    for (final d in diaries) {
      final t = d.time.toLocal();
      final day = DateTime(t.year, t.month, t.day);
      (grouped[day] ??= []).add(d);
    }
    if (grouped.isEmpty) return const {};

    final words = {
      for (final e in grouped.entries)
        e.key: e.value.fold<int>(
          0,
          (a, d) => a + TiptapContent.countCharacters(d.contentText),
        ),
    };
    final levelOf = heatmapLevelResolver(words.values);

    return {
      for (final e in grouped.entries)
        e.key: _dayOf(e.value, words[e.key]!, levelOf),
    };
  }

  DayWriting _dayOf(
    List<Diary> sameDay,
    int words,
    int Function(int, int) levelOf,
  ) {
    sameDay.sort((a, b) => a.time.compareTo(b.time));
    Diary? representative;
    String? cover;
    var coverIsVideo = false;
    var preview = '';
    for (final diary in sameDay) {
      if (cover == null) {
        cover = diary.imageName.firstOrNull ?? diary.videoName.firstOrNull;
        coverIsVideo = cover != null && diary.imageName.isEmpty;
      }
      if (preview.isEmpty) {
        preview = diarySnippet(diary.contentText, maxChars: 36);
      }
      if (cover != null || preview.isNotEmpty) representative ??= diary;
      if (cover != null && preview.isNotEmpty) break;
    }
    final entry = representative ?? sameDay.first;
    return DayWriting(
      count: sameDay.length,
      words: words,
      level: levelOf(sameDay.length, words),
      ids: [for (final d in sameDay) d.id],
      coverName: cover,
      coverIsVideo: coverIsVideo,
      categoryId: entry.categoryId,
      mood: entry.mood,
      preview: preview,
    );
  }

  int _streakDays(Iterable<DateTime> days) {
    if (days.isEmpty) return 0;
    final set = days.toSet();
    var streak = 0;
    var cursor = _today();
    if (!set.contains(cursor)) cursor = _dayBefore(cursor);
    while (set.contains(cursor)) {
      streak++;
      cursor = _dayBefore(cursor);
    }
    return streak;
  }

  int _thisMonthCount(List<Diary> diaries) {
    final now = DateTime.now();
    var count = 0;
    for (final d in diaries) {
      final t = d.time.toLocal();
      if (t.year == now.year && t.month == now.month) count++;
    }
    return count;
  }

  int _lastYearCount(Map<DateTime, DayWriting> byDay) {
    final today = _today();
    final from = DateTime(today.year, today.month, today.day - 364);
    var sum = 0;
    byDay.forEach((day, w) {
      if (!day.isBefore(from)) sum += w.count;
    });
    return sum;
  }

  static DateTime _dayBefore(DateTime day) =>
      DateTime(day.year, day.month, day.day - 1);

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }
}

int Function(int count, int words) heatmapLevelResolver(
  Iterable<int> dailyWords,
) {
  int byCount(int count, int _) => switch (count) {
    <= 1 => 2,
    2 => 3,
    _ => 4,
  };

  final sorted = dailyWords.toList()..sort();
  if (sorted.length < 8) return byCount;

  int at(double q) => sorted[((sorted.length - 1) * q).round()];
  final p25 = at(0.25), p50 = at(0.5), p75 = at(0.75);
  if (p75 <= p25) return byCount;

  return (_, w) => switch (w) {
    _ when w < p25 => 1,
    _ when w < p50 => 2,
    _ when w < p75 => 3,
    _ => 4,
  };
}

class DayWriting {
  final int count;
  final int words;

  final int level;

  final List<String> ids;

  final String? coverName;

  final bool coverIsVideo;

  final String? categoryId;
  final String preview;
  final DiaryMood? mood;

  const DayWriting({
    required this.count,
    required this.words,
    required this.level,
    required this.ids,
    required this.coverName,
    required this.coverIsVideo,
    required this.categoryId,
    required this.preview,
    this.mood,
  });
}

class DashboardStats {
  final int journalDays;
  final int diaryCount;
  final int wordCount;
  final int categoryCount;
  final int streakDays;
  final int thisMonthCount;
  final int tagCount;

  final Map<DateTime, DayWriting> byDay;

  final int lastYearCount;

  const DashboardStats({
    required this.journalDays,
    required this.diaryCount,
    required this.wordCount,
    required this.categoryCount,
    required this.streakDays,
    required this.thisMonthCount,
    required this.tagCount,
    required this.byDay,
    required this.lastYearCount,
  });
}
