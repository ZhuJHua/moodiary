import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/src/presentation/calendar/mobile_calendar_page.dart';

void main() {
  group('monthGeometry', () {
    test('周日打头：1 号是周日时前面不空格', () {
      expect(monthGeometry(DateTime(2026, 2), DateTime.sunday).leading, 0);
    });

    test('周日打头：1 号是周六时前面空六格', () {
      expect(monthGeometry(DateTime(2026, 8), DateTime.sunday).leading, 6);
    });

    test('周一被算成 1 格而不是 0 格', () {
      expect(monthGeometry(DateTime(2026, 6), DateTime.sunday).leading, 1);
    });

    test('天数覆盖 30 / 31 / 平年二月 / 闰年二月', () {
      expect(monthGeometry(DateTime(2026, 4), DateTime.sunday).days, 30);
      expect(monthGeometry(DateTime(2026, 8), DateTime.sunday).days, 31);
      expect(monthGeometry(DateTime(2026, 2), DateTime.sunday).days, 28);
      expect(monthGeometry(DateTime(2028, 2), DateTime.sunday).days, 29);
      expect(monthGeometry(DateTime(2026, 12), DateTime.sunday).days, 31);
    });

    test('传进来带时分秒也只看年月', () {
      final noisy = DateTime(2026, 8, 17, 23, 59, 59);
      expect(
        monthGeometry(noisy, DateTime.sunday),
        monthGeometry(DateTime(2026, 8), DateTime.sunday),
      );
    });
  });

  group('页码 ↔ 月份', () {
    final anchor = DateTime(2026, 8);

    test('锚月落在锚页上，来回换算不掉精度', () {
      for (var delta = -400; delta <= 400; delta++) {
        final month = DateTime(anchor.year, anchor.month + delta);
        final page = pageForMonth(anchor, month);
        expect(monthForPage(anchor, page), month, reason: 'delta=$delta');
      }
    });

    test('相邻页正好差一个月，跨年也是', () {
      final page = pageForMonth(anchor, DateTime(2026, 12));
      expect(monthForPage(anchor, page), DateTime(2026, 12));
      expect(monthForPage(anchor, page + 1), DateTime(2027, 1));
      expect(monthForPage(anchor, page - 12), DateTime(2025, 12));
      expect(monthForPage(anchor, page - 24), DateTime(2024, 12));
    });
  });

  group('页码 ↔ 年', () {
    const anchorYear = 2026;

    test('锚年落在锚页上，来回换算不掉精度', () {
      for (var delta = -100; delta <= 100; delta++) {
        final year = anchorYear + delta;
        final page = pageForYear(anchorYear, year);
        expect(
          yearForPage(anchorYear, page).year,
          year,
          reason: 'delta=$delta',
        );
      }
    });
  });
}
