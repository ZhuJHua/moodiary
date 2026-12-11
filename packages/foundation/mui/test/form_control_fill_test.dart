import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  final theme = buildMuiTheme(brightness: .light, accent: .blue);
  final colors = theme.colors;
  final danger = colors.danger;

  for (final (label, control, rest, hover, pressed) in [
    (
      'Alerts',
      MSwitchField(label: 'Alerts', value: false, onChanged: (_) {}),
      colors.fill,
      colors.fillHover,
      colors.fillPressed,
    ),
    (
      'Delete',
      MDangerRow(label: 'Delete', onPressed: () {}),
      danger.subtle,
      danger.subtleHover,
      danger.subtlePressed,
    ),
    (
      '1',
      LockPinPad(title: 'PIN', onCompleted: (_) {}),
      colors.fill,
      colors.fillHover,
      colors.fillPressed,
    ),
  ]) {
    testWidgets('$label paints a single rounded fill on hover and press', (
      tester,
    ) async {
      const imageKey = ValueKey('control');
      await tester.pumpWidget(
        MuiTestApp(
          theme: theme,
          home: Center(
            child: RepaintBoundary(
              key: imageKey,
              child: ColoredBox(
                color: MColors.white,
                child: SizedBox(width: 320, child: control),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final target = find.ancestor(
        of: find.text(label),
        matching: find.byType(MInkWell),
      );
      final ink = tester.widget<MInkWell>(target);
      if (control is LockPinPad) {
        expect(ink.shape, const CircleBorder());
      } else {
        expect(
          ink.borderRadius,
          BorderRadius.circular(MuiRadius.forHeight(theme.density.fieldMin)),
        );
      }
      final rect = tester.getRect(target);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(imageKey),
      );
      // Sample above the label, inside the fill, and just outside its corner.
      final inside = boundary.globalToLocal(
        rect.topCenter + const Offset(0, 3),
      );
      final corner = boundary.globalToLocal(rect.topLeft + const Offset(1, 1));
      Future<void> checkFill(Color expected) async {
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          try {
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            for (final (point, color) in [
              (inside, Color.alphaBlend(expected, MColors.white)),
              (corner, MColors.white),
            ]) {
              final offset =
                  4 * (point.dy.floor() * image.width + point.dx.floor());
              final argb = color.toARGB32();
              for (var channel = 0; channel < 3; channel++) {
                expect(
                  bytes.getUint8(offset + channel),
                  closeTo((argb >> (16 - 8 * channel)) & 255, 1),
                );
              }
            }
          } finally {
            image.dispose();
          }
        });
      }

      await checkFill(rest);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: rect.center);
      await tester.pumpAndSettle();
      await checkFill(hover);
      await mouse.down(rect.center);
      await tester.pump(kPressTimeout);
      await tester.pumpAndSettle();
      await checkFill(pressed);
      await mouse.up();
      await mouse.removePointer();
      await tester.pumpAndSettle();
      await checkFill(rest);
    });
  }
}
