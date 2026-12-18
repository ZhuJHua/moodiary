import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/window_bar.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('Windows close caption uses white on red only on hover', (
    tester,
  ) async {
    await tester.pumpWidget(
      TranslationProvider(
        child: const MuiTestApp(
          density: MuiDensity.pointer(),
          platform: .windows,
          home: WindowFrame(child: SizedBox.expand()),
        ),
      ),
    );
    final close = find.byIcon(LucideIcons.x);
    final original = tester.widget<Icon>(close).color;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(close));
    await tester.pumpAndSettle();
    expect(tester.widget<Icon>(close).color, MColors.white);
    expect(
      tester
          .widget<MInkWell>(
            find.ancestor(of: close, matching: find.byType(MInkWell)),
          )
          .hoverColor,
      const Color(0xFFC42B1C),
    );
    await mouse.moveTo(const Offset(10, 100));
    await tester.pumpAndSettle();
    expect(tester.widget<Icon>(close).color, original);
  });
}
