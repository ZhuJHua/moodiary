import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  test('barrier opacity participates in state token equality', () {
    const states = MuiStateTokens(pressedOpacity: 0.2);
    const darker = MuiStateTokens(pressedOpacity: 0.2, barrierOpacity: 0.64);
    expect(darker, isNot(states));
    expect(darker.pressedOpacity, states.pressedOpacity);
    expect(darker.barrierOpacity, 0.64);
  });
  test('motion springs participate in value equality', () {
    const motion = MuiMotion();
    final snappy = motion.springSnappy;
    expect((snappy.mass, snappy.stiffness, snappy.damping), (1, 700, 38.1));
    final equivalent = MuiMotion(
      springSnappy: SpringDescription(
        mass: snappy.mass,
        stiffness: 700,
        damping: 38.1,
      ),
    );
    expect(equivalent, motion);
    expect(equivalent.hashCode, motion.hashCode);
    const swapped = MuiMotion(
      springSnappy: SpringDescription(mass: 1, stiffness: 380, damping: 39),
    );
    expect(swapped, isNot(motion));
  });
  test('external focus ring has independent width and gap', () {
    const borders = MuiBorders();
    const wider = MuiBorders(focusRing: 4);
    expect(borders.ring, 1.5);
    expect(borders.focusRing, 2);
    expect(borders.ringOffset, 2);
    expect(borders, isNot(wider));
  });
  test('同心圆角：内层 = 外层 − 间距', () {
    const outer = BorderRadius.all(Radius.circular(24));
    expect(
      MuiRadius.inside(outer, 8),
      const BorderRadius.all(Radius.circular(16)),
    );
    expect(
      MuiRadius.inside(outer, 16),
      const BorderRadius.all(Radius.circular(8)),
    );
  });

  test('间距大过外层半径时夹到直角，不给负数', () {
    expect(
      MuiRadius.inside(const BorderRadius.all(Radius.circular(12)), 20),
      BorderRadius.zero,
    );
  });

  test('逐角计算，不把非对称圆角抹平', () {
    const outer = BorderRadius.only(
      topLeft: Radius.circular(24),
      bottomRight: Radius.circular(8),
    );
    final inner = MuiRadius.inside(outer, 6);
    expect(inner.topLeft, const Radius.circular(18));
    expect(inner.bottomRight, const Radius.circular(2));
    expect(inner.topRight, Radius.zero);
  });

  test('uses explicit color when set', () {
    expect(
      categoryColorOf(colorValue: 0xFF42A5F5, id: 'x'),
      const Color(0xFF42A5F5),
    );
  });

  test('derives a stable palette color when unset', () {
    final a = categoryColorOf(colorValue: null, id: 'cat-123');
    final b = categoryColorOf(colorValue: null, id: 'cat-123');
    expect(a, b);
    expect(kCategoryPalette.contains(a), isTrue);
  });

  test('control radius changes at 28, 36 and 48', () {
    const heights = [23.9, 24.0, 27.9, 28.0, 35.9, 36.0, 47.9, 48.0];
    expect(heights.map(MuiRadius.forHeight), [4, 4, 4, 6, 6, 8, 8, 12]);
  });

  for (final brightness in Brightness.values) {
    test(
      '$brightness fallback, equality and discrete density interpolation',
      () {
        const touch = MuiDensity.touch();
        const pointer = MuiDensity.pointer();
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
