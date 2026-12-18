import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/window_bounds.dart';
import 'package:mui/mui.dart';

void main() {
  const primary = Rect.fromLTWH(0, 24, 1600, 1000);
  const left = Rect.fromLTWH(-1440, 0, 1440, 900);

  test('centers on primary at first launch or after losing a display', () {
    for (final saved in [
      null,
      const Rect.fromLTWH(2400, 40, 1200, 800),
      const Rect.fromLTWH(double.nan, 0, 10, 10),
    ]) {
      expect(
        fitWindowBounds(saved, [primary, left]),
        const Rect.fromLTWH(200, 124, 1200, 800),
      );
    }
  });

  test(
    'keeps the display with the largest overlap and exposes the caption',
    () {
      expect(
        fitWindowBounds(const Rect.fromLTWH(-900, -50, 1200, 800), [
          primary,
          left,
        ]),
        const Rect.fromLTWH(-1200, 0, 1200, 800),
      );
      const saved = Rect.fromLTWH(-1160, 50, 960, 640);
      expect(fitWindowBounds(saved, [primary, left]), saved);
    },
  );

  test(
    'the smaller selected display caps both bounds and the native minimum',
    () {
      const small = Rect.fromLTWH(-800, 20, 800, 520);
      final bounds = fitWindowBounds(const Rect.fromLTWH(-710, 50, 880, 600), [
        primary,
        small,
      ]);
      expect(bounds, small);
      expect(effectiveMinimum(bounds.size), small.size);
      expect(effectiveMinimum(primary.size), minimumWindowSize);
    },
  );

  test('constrains size to minimum and available work area', () {
    expect(
      fitWindowBounds(const Rect.fromLTWH(20, 44, 400, 400), [primary]),
      const Rect.fromLTWH(20, 44, 880, 600),
    );
    expect(
      fitWindowBounds(const Rect.fromLTWH(0, 0, 3000, 2000), [primary]),
      primary,
    );
    expect(
      fitWindowBounds(null, [const Rect.fromLTWH(0, 24, 800, 500)]),
      const Rect.fromLTWH(0, 24, 800, 500),
    );
  });
}
