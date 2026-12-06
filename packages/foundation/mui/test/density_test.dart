import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  const touch = MuiDensity.touch();
  const pointer = MuiDensity.pointer();

  testWidgets('a density-only switch resizes a row on the first frame', (
    tester,
  ) async {
    final row = find.byType(MListTile);
    for (final (density, tileHeight) in [
      (touch, 56),
      (pointer, 48),
      (touch, 56),
    ]) {
      final data = buildMuiTheme(brightness: .light, density: density);
      await tester.pumpWidget(
        MuiTestApp(
          home: AnimatedMuiTheme(
            data: data,
            duration: const Duration(seconds: 1),
            child: const Column(children: [MListTile(title: 'Row')]),
          ),
        ),
      );
      expect(tester.element(row).theme.tokens.density, density);
      expect(tester.getSize(row).height, tileHeight);
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getSize(row).height, tileHeight);
    }
  });

  test('control radius changes at 28, 36 and 52', () {
    const heights = [23.9, 24.0, 27.9, 28.0, 35.9, 36.0, 51.9, 52.0];
    expect(heights.map(MuiRadius.forHeight), [4, 4, 4, 6, 6, 8, 8, 12]);
  });

  for (final brightness in Brightness.values) {
    test(
      '$brightness fallback, equality and discrete density interpolation',
      () {
        final first = MuiTokens.fallback(brightness);
        final equal = MuiTokens.fallback(brightness);
        final second = first.copyWith(density: pointer);
        expect(first.density, touch);
        expect(first, equal);
        expect(first.hashCode, equal.hashCode);
        expect(second, isNot(first));
        expect(second.copyWith(), second);
        for (final fraction in [0.0, 0.49, 0.5, 1.0]) {
          expect(
            first.lerp(second, fraction).density,
            fraction < 0.5 ? touch : pointer,
          );
        }
        expect(
          buildMuiTheme(brightness: brightness),
          buildMuiTheme(brightness: brightness, density: touch),
        );
      },
    );
  }
}
