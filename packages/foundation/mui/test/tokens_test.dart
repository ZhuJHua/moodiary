import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  group('MuiTokens', () {
    test('supports value equality across token groups', () {
      const states = MuiStateTokens(pressedOpacity: 0.2);
      const darker = MuiStateTokens(pressedOpacity: 0.2, barrierOpacity: 0.64);
      expect(darker, isNot(states));
      expect(buildMuiTheme(brightness: .light).states.barrierOpacity, 0.4);
      expect(buildMuiTheme(brightness: .dark).states.barrierOpacity, 0.6);

      const motion = MuiMotion();
      final equivalentMotion = MuiMotion(
        springSnappy: SpringDescription(
          mass: motion.springSnappy.mass,
          stiffness: motion.springSnappy.stiffness,
          damping: motion.springSnappy.damping,
        ),
      );
      expect(equivalentMotion, motion);
      expect(equivalentMotion.hashCode, motion.hashCode);
      expect(
        const MuiMotion(
          springSnappy: SpringDescription(mass: 1, stiffness: 380, damping: 39),
        ),
        isNot(motion),
      );

      const borders = MuiBorders();
      expect(borders, isNot(const MuiBorders(focusRing: 4)));
      expect(borders.focusRing, 2);
      expect(borders.ringOffset, 2);
    });

    test(
      'interpolates continuous radii and switches density discretely at 0.5',
      () {
        const touch = MuiDensity.touch();
        const pointer = MuiDensity.pointer();
        final first = MuiTokens.fallback(.light);
        final second = first.copyWith(
          radii: const MuiRadii(lg: 24),
          density: pointer,
        );
        expect(first.density, touch);
        expect(first, MuiTokens.fallback(.light));
        expect(second, isNot(first));
        expect(first.lerp(second, .25).radii.lg, 18);
        for (final t in [0.0, 0.49, 0.5, 1.0]) {
          expect(first.lerp(second, t).density, t < 0.5 ? touch : pointer);
        }
      },
    );
  });

  group('MuiRadius', () {
    test('computes concentric inner radii per corner and clamps at zero', () {
      const outer = BorderRadius.all(Radius.circular(24));
      expect(
        MuiRadius.inside(outer, 8),
        const BorderRadius.all(Radius.circular(16)),
      );
      expect(
        MuiRadius.inside(const BorderRadius.all(Radius.circular(12)), 20),
        BorderRadius.zero,
      );

      const asymmetric = BorderRadius.only(
        topLeft: Radius.circular(24),
        bottomRight: Radius.circular(8),
      );
      final inner = MuiRadius.inside(asymmetric, 6);
      expect(inner.topLeft, const Radius.circular(18));
      expect(inner.bottomRight, const Radius.circular(2));
      expect(inner.topRight, Radius.zero);
    });

    test('control radius steps at 28, 36, and 48', () {
      const heights = [23.9, 24.0, 27.9, 28.0, 35.9, 36.0, 47.9, 48.0];
      expect(heights.map(MuiRadius.forHeight), [4, 4, 4, 6, 6, 8, 8, 12]);
    });
  });

  group('categoryColorOf', () {
    test('uses explicit color or derives a stable palette entry', () {
      expect(
        categoryColorOf(colorValue: 0xFF42A5F5, id: 'x'),
        const Color(0xFF42A5F5),
      );
      final a = categoryColorOf(colorValue: null, id: 'cat-123');
      final b = categoryColorOf(colorValue: null, id: 'cat-123');
      expect(a, b);
      expect(kCategoryPalette, contains(a));
    });
  });
}
