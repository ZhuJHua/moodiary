import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  test(
    'barrier opacity participates in state token overrides and interpolation',
    () {
      const states = MuiStateTokens(pressedOpacity: 0.2);
      final darker = states.copyWith(barrierOpacity: 0.64);
      expect(darker, isNot(states));
      expect(darker.pressedOpacity, states.pressedOpacity);
      expect(
        MuiStateTokens.lerp(states, darker, 0.5).barrierOpacity,
        closeTo(0.48, 1e-9),
      );
    },
  );
  test('motion springs participate in value equality and discrete lerp', () {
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
    expect(MuiMotion.lerp(motion, swapped, .49), same(motion));
    expect(MuiMotion.lerp(motion, swapped, .5), same(swapped));
  });
  test('external focus ring has independent width and gap', () {
    const borders = MuiBorders();
    const wider = MuiBorders(focusRing: 4);
    expect(borders.ring, 1.5);
    expect(borders.focusRing, 2);
    expect(borders.ringOffset, 2);
    expect(borders, isNot(wider));
    expect(MuiBorders.lerp(borders, wider, 0.5).focusRing, 3);
  });
  test('同心圆角：内层 = 外层 − 间距', () {
    expect(
      MuiRadius.inside(MuiRadius.xl, 8),
      const BorderRadius.all(Radius.circular(16)),
    );
    expect(
      MuiRadius.inside(MuiRadius.xl, 16),
      const BorderRadius.all(Radius.circular(8)),
    );
  });

  test('间距大过外层半径时夹到直角，不给负数', () {
    expect(MuiRadius.inside(MuiRadius.md, 20), BorderRadius.zero);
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
}
