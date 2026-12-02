import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_models/moodiary_models.dart';

void main() {
  group('DayWriting value equality', () {
    DayWriting make({
      int count = 2,
      int words = 120,
      int level = 3,
      List<String>? ids,
      String? coverName = 'cover.jpg',
      bool coverIsVideo = false,
      String? categoryId = 'cat-1',
      String preview = 'hello',
      DiaryMood? mood = DiaryMood.good,
    }) => DayWriting(
      count: count,
      words: words,
      level: level,
      ids: ids ?? ['a', 'b'],
      coverName: coverName,
      coverIsVideo: coverIsVideo,
      categoryId: categoryId,
      preview: preview,
      mood: mood,
    );

    test('equal instances with distinct list instances compare equal', () {
      final a = make(ids: ['a', 'b']);
      final b = make(ids: ['a', 'b']);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('differs when any field or list element changes', () {
      final base = make();

      expect(base, isNot(equals(make(count: 3))));
      expect(base, isNot(equals(make(ids: ['a', 'c']))));
      expect(base, isNot(equals(make(coverName: null))));
      expect(base, isNot(equals(make(mood: DiaryMood.great))));
      expect(base.copyWith(mood: null).mood, isNull);
    });
  });

  group('DashboardStats value equality', () {
    DashboardStats make({
      int journalDays = 10,
      int diaryCount = 12,
      int wordCount = 1000,
      int categoryCount = 3,
      int streakDays = 4,
      int thisMonthCount = 5,
      int tagCount = 2,
      Map<DateTime, DayWriting>? byDay,
      int lastYearCount = 12,
    }) => DashboardStats(
      journalDays: journalDays,
      diaryCount: diaryCount,
      wordCount: wordCount,
      categoryCount: categoryCount,
      streakDays: streakDays,
      thisMonthCount: thisMonthCount,
      tagCount: tagCount,
      byDay:
          byDay ??
          {
            DateTime(2026, 4, 1): const DayWriting(
              count: 1,
              words: 50,
              level: 2,
              ids: ['d1'],
              coverName: null,
              coverIsVideo: false,
              categoryId: null,
              preview: 'first',
            ),
          },
      lastYearCount: lastYearCount,
    );

    test('equal instances with distinct maps and entries compare equal', () {
      final a = make(
        byDay: {
          DateTime(2026, 4, 1): DayWriting(
            count: 1,
            words: 50,
            level: 2,
            ids: List<String>.of(const ['d1']),
            coverName: null,
            coverIsVideo: false,
            categoryId: null,
            preview: 'first',
          ),
        },
      );
      final b = make(
        byDay: {
          DateTime(2026, 4, 1): DayWriting(
            count: 1,
            words: 50,
            level: 2,
            ids: List<String>.of(const ['d1']),
            coverName: null,
            coverIsVideo: false,
            categoryId: null,
            preview: 'first',
          ),
        },
      );

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('differs when scalar or nested DayWriting field changes', () {
      final base = make();

      expect(base, isNot(equals(make(streakDays: 5))));
      expect(base, isNot(equals(make(byDay: const {}))));
      expect(
        base,
        isNot(
          equals(
            make(
              byDay: {
                DateTime(2026, 4, 1): const DayWriting(
                  count: 1,
                  words: 51,
                  level: 2,
                  ids: ['d1'],
                  coverName: null,
                  coverIsVideo: false,
                  categoryId: null,
                  preview: 'first',
                ),
              },
            ),
          ),
        ),
      );
    });
  });
}
