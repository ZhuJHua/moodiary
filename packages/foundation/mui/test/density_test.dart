import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  const touch = MuiDensity.touch();
  const pointer = MuiDensity.pointer();

  test('density presets define control, row and container geometry', () {
    List<double> geometry(MuiDensity density) => [
      density.controlSm,
      density.controlMd,
      density.controlLg,
      density.hitTarget,
      density.fieldMin,
      density.rowOneLineMin,
      density.rowTwoLineMin,
      density.menuItemMin,
      density.icon,
      density.containerScale,
      density.scrollbarThickness,
    ];
    expect(touch.mode, MuiInputMode.touch);
    expect(pointer.mode, MuiInputMode.pointer);
    expect(geometry(touch), [32, 40, 56, 48, 48, 56, 72, 40, 20, 1, 4]);
    expect(geometry(pointer), [24, 32, 40, 24, 32, 40, 56, 32, 16, .5, 8]);
    expect(touch.controlRadius, 8);
    expect(pointer.controlRadius, 6);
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
