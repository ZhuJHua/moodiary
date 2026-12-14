import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/primitives/shape.dart'
    show MSliverClipRSuperellipse;
import 'package:mui/testing.dart';

Widget _probe(
  void Function(BorderRadius?) read, [
  Widget child = const SizedBox.expand(),
]) => Builder(
  builder: (context) {
    read(MuiRadius.of(context));
    return child;
  },
);

void main() {
  group('MuiShape and MuiRadii', () {
    test(
      'adjustRadius expands non-zero corners and clamps negatives at zero',
      () {
        const mixed = BorderRadius.only(
          topLeft: Radius.circular(10),
          bottomLeft: Radius.elliptical(4, 8),
          bottomRight: Radius.circular(2),
        );
        expect(MuiShape.adjustRadius(mixed, 0), mixed);
        expect(
          MuiShape.adjustRadius(mixed, 3),
          const BorderRadius.only(
            topLeft: Radius.circular(13),
            bottomLeft: Radius.elliptical(7, 11),
            bottomRight: Radius.circular(5),
          ),
        );
        expect(MuiShape.adjustRadius(BorderRadius.zero, 4), BorderRadius.zero);
        expect(MuiShape.adjustRadius(mixed, -5), MuiRadius.inside(mixed, 5));
      },
    );

    test(
      'containerBorderRadius, innerRadius, and MuiRadii.lerp follow density',
      () {
        const a = MuiRadii(sm: 4, md: 8, lg: 12, xl: 20, full: 100);
        const b = MuiRadii(sm: 12, md: 16, lg: 24, xl: 36, full: 500);
        expect(
          MuiRadii.lerp(a, b, 0.5),
          const MuiRadii(sm: 8, md: 12, lg: 18, xl: 28, full: 300),
        );

        final touch = buildMuiTheme(
          brightness: .light,
          radii: const MuiRadii(lg: 20),
        );
        expect(touch.containerBorderRadius(.group), BorderRadius.circular(20));
        expect(touch.containerBorderRadius(.modal), BorderRadius.circular(30));
        expect(touch.innerRadius(.group, 6), BorderRadius.circular(14));
        expect(touch.innerRadius(.group, 25), BorderRadius.zero);

        final pointer = buildMuiTheme(
          brightness: .light,
          density: const MuiDensity.pointer(),
        );
        expect(pointer.containerBorderRadius(.group), BorderRadius.circular(8));
        expect(
          pointer.containerBorderRadius(.modal),
          BorderRadius.circular(12),
        );
        expect(pointer.innerRadius(.modal, 4), BorderRadius.circular(8));
      },
    );
  });

  group('MClip and MSliverClipRSuperellipse', () {
    testWidgets(
      'MClip uses ClipRSuperellipse and skips clipping on Clip.none',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            home: Center(
              child: MClip.circular(
                radius: 14,
                child: const SizedBox.square(dimension: 60),
              ),
            ),
          ),
        );
        final clip = tester.widget<ClipRSuperellipse>(
          find.byType(ClipRSuperellipse),
        );
        expect(
          (clip.borderRadius, clip.clipBehavior),
          (BorderRadius.circular(14), Clip.antiAlias),
        );

        await tester.pumpWidget(
          const MuiTestApp(
            home: Center(
              child: MClip(
                borderRadius: BorderRadius.all(Radius.circular(16)),
                clipBehavior: Clip.none,
                child: SizedBox.square(dimension: 60),
              ),
            ),
          ),
        );
        expect(find.byType(ClipRSuperellipse), findsNothing);
      },
    );

    testWidgets('MSliverClipRSuperellipse clips hit tests at G2 corners', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MuiTestApp(
          theme: buildMuiTheme(
            brightness: .light,
            radii: const MuiRadii(lg: 32),
          ),
          home: MScaffold(
            body: CustomScrollView(
              slivers: [
                MSliverSettingGroup(
                  children: [
                    MListTile(
                      title: 'First',
                      isFirst: true,
                      isLast: true,
                      onTap: () => taps++,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(
        tester
            .widget<MSliverClipRSuperellipse>(
              find.byType(MSliverClipRSuperellipse),
            )
            .borderRadius,
        BorderRadius.circular(32),
      );
      final rect = tester.getRect(find.byType(MListTile));
      // (2, 2) lies outside a 32px G2 corner; center lies inside.
      await tester.tapAt(rect.topLeft + const Offset(2, 2));
      expect(taps, 0);
      await tester.tapAt(rect.center);
      expect(taps, 1);
    });
  });

  group('MuiRadiusScope and container radius propagation', () {
    testWidgets(
      'MSurface, MListGroup, and MGlassContainer publish container radius',
      (tester) async {
        BorderRadius? outside, outer, inner, group, glass, circle;
        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              body: _probe(
                (r) => outside = r,
                Column(
                  children: [
                    MSurface(
                      child: _probe(
                        (r) => outer = r,
                        MSurface(
                          radius: 10,
                          child: _probe((r) => inner = r, const Text('nested')),
                        ),
                      ),
                    ),
                    MListGroup(
                      children: [
                        _probe((r) => group = r, const MListTile(title: 'Row')),
                      ],
                    ),
                    SizedBox(
                      width: 120,
                      height: 48,
                      child: MGlassContainer.card(
                        borderRadius: 22,
                        child: _probe((r) => glass = r),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: MGlassContainer.circle(
                        child: _probe((r) => circle = r),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(outside, isNull);
        expect(outer, BorderRadius.circular(16));
        expect(inner, BorderRadius.circular(10));
        expect(group, BorderRadius.circular(16));
        expect(glass, BorderRadius.circular(22));
        expect(circle, isNull);
      },
    );

    testWidgets('MSheet and MAlert follow touch and pointer modal radii', (
      tester,
    ) async {
      for (final (density, modal, sheet) in [
        (
          const MuiDensity.touch(),
          BorderRadius.circular(24),
          const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        (
          const MuiDensity.pointer(),
          BorderRadius.circular(12),
          BorderRadius.circular(12),
        ),
      ]) {
        BorderRadius? sheetRadius;
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: const MScaffold(body: Text('host')),
          ),
        );
        final host = tester.element(find.text('host'));

        unawaited(
          MSheet.show<void>(
            host,
            builder: (ctx) {
              sheetRadius = MuiRadius.of(ctx);
              return const Text('sheet');
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(sheetRadius, sheet);
        Navigator.of(host).pop();
        await tester.pumpAndSettle();

        unawaited(MAlert.show<void>(host, title: 'alert', actions: const []));
        await tester.pumpAndSettle();
        final clip = find
            .ancestor(
              of: find.text('alert'),
              matching: find.byType(ClipRSuperellipse),
            )
            .first;
        expect(tester.widget<ClipRSuperellipse>(clip).borderRadius, modal);
        Navigator.of(host).pop();
        await tester.pumpAndSettle();
      }
    });
  });
}
