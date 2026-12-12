import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/primitives/shape.dart'
    show MSliverClipRSuperellipse;
import 'package:mui/testing.dart';

void main() {
  group('MuiShape helpers', () {
    test('rounded and circular build RoundedSuperellipseBorder with side', () {
      const side = BorderSide(color: Color(0xFF336699), width: 1.5);
      const directional = BorderRadiusDirectional.only(
        topStart: Radius.circular(12),
        bottomEnd: Radius.circular(6),
      );
      final rounded = MuiShape.rounded(directional, side: side);
      expect(rounded, isA<RoundedSuperellipseBorder>());
      expect(rounded.borderRadius, directional);
      expect(rounded.side, side);

      const md = BorderRadius.all(Radius.circular(12));
      final defaultRounded = MuiShape.rounded(md);
      expect(defaultRounded.borderRadius, md);
      expect(defaultRounded.side, BorderSide.none);

      final circular = MuiShape.circular(10, side: side);
      expect(circular, isA<RoundedSuperellipseBorder>());
      expect(circular.borderRadius, BorderRadius.circular(10));
      expect(circular.side, side);

      final defaultCircular = MuiShape.circular(14);
      expect(defaultCircular.borderRadius, BorderRadius.circular(14));
      expect(defaultCircular.side, BorderSide.none);
    });

    test('decoration builds ShapeDecoration backed by superellipse border', () {
      const color = Color(0xFF112233);
      const gradient = LinearGradient(
        colors: [Color(0xFF000000), Color(0xFFFFFFFF)],
      );
      const shadows = [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ];
      const side = BorderSide(color: Color(0xFF445566), width: 2);
      const lg = BorderRadius.all(Radius.circular(16));
      const sm = BorderRadius.all(Radius.circular(8));
      final decoration = MuiShape.decoration(
        color: color,
        shadows: shadows,
        borderRadius: lg,
        side: side,
      );
      expect(decoration, isA<ShapeDecoration>());
      expect(decoration.color, color);
      expect(decoration.shadows, shadows);
      final shape = decoration.shape as RoundedSuperellipseBorder;
      expect(shape.borderRadius, lg);
      expect(shape.side, side);

      final gradientDecoration = MuiShape.decoration(
        gradient: gradient,
        borderRadius: sm,
      );
      expect(gradientDecoration.gradient, gradient);
      expect(gradientDecoration.color, isNull);
      expect(
        (gradientDecoration.shape as RoundedSuperellipseBorder).borderRadius,
        sm,
      );
    });

    test('adjustRadius handles zero, positive, and negative deltas', () {
      const mixed = BorderRadius.only(
        topLeft: Radius.circular(10),
        topRight: Radius.zero,
        bottomLeft: Radius.elliptical(4, 8),
        bottomRight: Radius.circular(2),
      );

      // delta == 0 returns identical corners.
      expect(MuiShape.adjustRadius(mixed, 0), mixed);

      // Positive delta expands non-zero corners and keeps Radius.zero sharp.
      expect(
        MuiShape.adjustRadius(mixed, 3),
        const BorderRadius.only(
          topLeft: Radius.circular(13),
          topRight: Radius.zero,
          bottomLeft: Radius.elliptical(7, 11),
          bottomRight: Radius.circular(5),
        ),
      );
      expect(MuiShape.adjustRadius(BorderRadius.zero, 4), BorderRadius.zero);

      // Negative delta shrinks corners and clamps at zero.
      expect(
        MuiShape.adjustRadius(mixed, -5),
        const BorderRadius.only(
          topLeft: Radius.circular(5),
          topRight: Radius.zero,
          bottomLeft: Radius.elliptical(0, 3),
          bottomRight: Radius.zero,
        ),
      );
      expect(MuiShape.adjustRadius(mixed, -5), MuiRadius.inside(mixed, 5));
    });
  });

  group('MClip', () {
    testWidgets('uses ClipRSuperellipse when clipping and skips on Clip.none', (
      tester,
    ) async {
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
      expect(clip.borderRadius, BorderRadius.circular(14));
      expect(clip.clipBehavior, Clip.antiAlias);

      const lg = BorderRadius.all(Radius.circular(16));
      await tester.pumpWidget(
        const MuiTestApp(
          home: Center(
            child: MClip(
              borderRadius: lg,
              clipBehavior: Clip.hardEdge,
              child: SizedBox.square(dimension: 60),
            ),
          ),
        ),
      );
      final hardClip = tester.widget<ClipRSuperellipse>(
        find.byType(ClipRSuperellipse),
      );
      expect(hardClip.borderRadius, lg);
      expect(hardClip.clipBehavior, Clip.hardEdge);

      await tester.pumpWidget(
        const MuiTestApp(
          home: Center(
            child: MClip(
              borderRadius: lg,
              clipBehavior: Clip.none,
              child: SizedBox.square(dimension: 60),
            ),
          ),
        ),
      );
      expect(find.byType(ClipRSuperellipse), findsNothing);
      expect(find.byType(SizedBox), findsOneWidget);
    });
  });

  group('MSliverClipRSuperellipse', () {
    testWidgets('clips painting and hit-tests inside vs outside superellipse', (
      tester,
    ) async {
      var taps = 0;
      final theme = buildMuiTheme(
        brightness: .light,
        radii: const MuiRadii(lg: 32),
      );
      await tester.pumpWidget(
        MuiTestApp(
          theme: theme,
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

      final sliverClip = find.byType(MSliverClipRSuperellipse);
      expect(sliverClip, findsOneWidget);
      expect(
        tester.widget<MSliverClipRSuperellipse>(sliverClip).borderRadius,
        BorderRadius.circular(32),
      );

      final tileRect = tester.getRect(find.byType(MListTile));
      // Point at (2, 2) inside the bounding box lies outside a 32px G2 corner.
      await tester.tapAt(tileRect.topLeft + const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(taps, 0);

      // Center of the tile lies well inside the superellipse clip.
      await tester.tapAt(tileRect.center);
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  });

  group('MuiRadiusScope propagation', () {
    testWidgets('MSurface publishes radiusOf and nests inner overrides', (
      tester,
    ) async {
      BorderRadius? outside;
      BorderRadius? outerSurface;
      BorderRadius? innerSurface;
      BorderRadius? surfaceHelper;

      await tester.pumpWidget(
        MuiTestApp(
          home: Builder(
            builder: (outerContext) {
              outside = MuiRadius.of(outerContext);
              return MSurface(
                child: Builder(
                  builder: (firstContext) {
                    outerSurface = MuiRadius.of(firstContext);
                    surfaceHelper = MSurface.radiusOf(firstContext);
                    return MSurface(
                      radius: 10,
                      child: Builder(
                        builder: (secondContext) {
                          innerSurface = MSurface.radiusOf(secondContext);
                          return const Text('nested');
                        },
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );

      expect(outside, isNull);
      expect(outerSurface, BorderRadius.circular(16));
      expect(surfaceHelper, outerSurface);
      expect(innerSurface, BorderRadius.circular(10));
    });

    for (final (density, expected) in [
      (
        const MuiDensity.touch(),
        const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      (const MuiDensity.pointer(), BorderRadius.circular(12)),
    ]) {
      testWidgets('MSheet publishes modal radius in ${density.mode}', (
        tester,
      ) async {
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
            builder: (context) {
              sheetRadius = MuiRadius.of(context);
              return const Text('sheet body');
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(sheetRadius, expected);
        Navigator.of(host).pop();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('MListGroup and MGlassContainer publish container radius', (
      tester,
    ) async {
      BorderRadius? groupRadius;
      BorderRadius? defaultGlassRadius;
      BorderRadius? customGlassRadius;
      BorderRadius? circleGlassRadius;

      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: Column(
              children: [
                MListGroup(
                  children: [
                    Builder(
                      builder: (context) {
                        groupRadius = MuiRadius.of(context);
                        return const MListTile(title: 'Row');
                      },
                    ),
                  ],
                ),
                SizedBox(
                  width: 160,
                  height: 60,
                  child: MGlassContainer(
                    child: Builder(
                      builder: (context) {
                        defaultGlassRadius = MuiRadius.of(context);
                        return const SizedBox.expand();
                      },
                    ),
                  ),
                ),
                SizedBox(
                  width: 160,
                  height: 60,
                  child: MGlassContainer.card(
                    borderRadius: 22,
                    child: Builder(
                      builder: (context) {
                        customGlassRadius = MuiRadius.of(context);
                        return const SizedBox.expand();
                      },
                    ),
                  ),
                ),
                SizedBox(
                  width: 60,
                  height: 60,
                  child: MGlassContainer.circle(
                    child: Builder(
                      builder: (context) {
                        circleGlassRadius = MuiRadius.of(context);
                        return const SizedBox.expand();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(groupRadius, BorderRadius.circular(16));
      expect(defaultGlassRadius, BorderRadius.circular(16));
      expect(customGlassRadius, BorderRadius.circular(22));
      expect(circleGlassRadius, isNull);
    });
  });

  group('MuiRadii and MuiThemeData radius helpers', () {
    test('MuiRadii.lerp interpolates every scale token', () {
      const a = MuiRadii(sm: 4, md: 8, lg: 12, xl: 20, full: 100);
      const b = MuiRadii(sm: 12, md: 16, lg: 24, xl: 36, full: 500);

      expect(MuiRadii.lerp(a, b, 0), a);
      expect(MuiRadii.lerp(a, b, 1), b);
      expect(
        MuiRadii.lerp(a, b, 0.5),
        const MuiRadii(sm: 8, md: 12, lg: 18, xl: 28, full: 300),
      );

      final themeA = buildMuiTheme(brightness: .light, radii: a);
      final themeB = buildMuiTheme(brightness: .light, radii: b);
      expect(
        MuiThemeData.lerp(themeA, themeB, 0.5).radii,
        const MuiRadii(sm: 8, md: 12, lg: 18, xl: 28, full: 300),
      );
    });

    test('containerBorderRadius and innerRadius follow density and clamp', () {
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
      expect(pointer.containerBorderRadius(.modal), BorderRadius.circular(12));
      expect(pointer.innerRadius(.modal, 4), BorderRadius.circular(8));
      expect(pointer.innerRadius(.group, 10), BorderRadius.zero);
    });
  });

  group('MInkWell concentric focus ring', () {
    Future<Finder> pumpAndFocus(
      WidgetTester tester,
      MInkWell inkWell, {
      bool inset = false,
    }) async {
      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(body: Center(child: inkWell)),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      if (inset) {
        return find.descendant(
          of: find.byType(MInkWell),
          matching: find.byType(CustomPaint),
        );
      }
      final ring = find.byType(CompositedTransformFollower);
      expect(ring, findsOneWidget);
      return find.descendant(of: ring, matching: find.byType(CustomPaint));
    }

    testWidgets(
      'paints concentric superellipse for RoundedSuperellipseBorder',
      (tester) async {
        final painter = await pumpAndFocus(
          tester,
          MInkWell(
            shape: MuiShape.rounded(
              const BorderRadius.only(
                topLeft: Radius.circular(10),
                topRight: Radius.zero,
                bottomLeft: Radius.circular(10),
                bottomRight: Radius.zero,
              ),
            ),
            onTap: () {},
            child: const SizedBox(width: 80, height: 40),
          ),
        );
        expect(painter, findsOneWidget);
        expect(
          painter,
          paints..rsuperellipse(
            strokeWidth: 2,
            rsuperellipse: const BorderRadius.only(
              topLeft: Radius.circular(13),
              topRight: Radius.zero,
              bottomLeft: Radius.circular(13),
              bottomRight: Radius.zero,
            ).toRSuperellipse(const Rect.fromLTWH(1, 1, 86, 46)),
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('paints concentric rrect for RoundedRectangleBorder', (
      tester,
    ) async {
      final painter = await pumpAndFocus(
        tester,
        MInkWell(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          onTap: () {},
          child: const SizedBox(width: 80, height: 40),
        ),
      );
      expect(painter, findsOneWidget);
      expect(
        painter,
        paints..rrect(
          strokeWidth: 2,
          rrect: RRect.fromRectAndRadius(
            const Rect.fromLTWH(1, 1, 86, 46),
            const Radius.circular(11),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('paints concentric superellipse for borderRadius and inset', (
      tester,
    ) async {
      final ringPainter = await pumpAndFocus(
        tester,
        MInkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {},
          child: const SizedBox(width: 80, height: 40),
        ),
      );
      expect(ringPainter, findsOneWidget);
      expect(
        ringPainter,
        paints..rsuperellipse(
          strokeWidth: 2,
          rsuperellipse: RSuperellipse.fromRectAndRadius(
            const Rect.fromLTWH(1, 1, 86, 46),
            const Radius.circular(15),
          ),
        ),
      );

      final insetPainter = await pumpAndFocus(
        tester,
        MInkWell(
          borderRadius: BorderRadius.circular(12),
          focusIndicator: MFocusIndicator.inset,
          onTap: () {},
          child: const SizedBox(width: 80, height: 40),
        ),
        inset: true,
      );
      expect(insetPainter, findsOneWidget);
      expect(
        insetPainter,
        paints..rsuperellipse(
          strokeWidth: 2,
          rsuperellipse: RSuperellipse.fromRectAndRadius(
            const Rect.fromLTWH(1, 1, 78, 38),
            const Radius.circular(11),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('paints outer path cleanly for StadiumBorder', (tester) async {
      final painter = await pumpAndFocus(
        tester,
        MInkWell(
          shape: const StadiumBorder(),
          onTap: () {},
          child: const SizedBox(width: 80, height: 40),
        ),
      );
      expect(painter, findsOneWidget);
      expect(painter, paints..path(strokeWidth: 2));
      expect(tester.takeException(), isNull);
    });
  });
}
