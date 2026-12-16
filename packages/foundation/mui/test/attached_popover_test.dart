import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'opens above the trigger, keeps editor focus and pins the footer',
    (tester) async {
      final portal = OverlayPortalController();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var outside = 0;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: Column(
            children: [
              MButton(label: 'outside', onPressed: () => outside++),
              const Spacer(),
              MAttachedPopover(
                controller: portal,
                width: 240,
                maxHeight: 180,
                footer: MButton(label: 'footer', onPressed: portal.hide),
                builder: (_) => ListView.builder(
                  itemExtent: 40,
                  itemCount: 20,
                  itemBuilder: (_, i) => Text('option $i'),
                ),
                child: MButton(label: 'open', onPressed: portal.toggle),
              ),
              MField(groupId: portal, focusNode: focus, autofocus: true),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final trigger = find.byType(MAttachedPopover);
      Future<void> open() async {
        await tester.tapAt(
          tester.getCenter(trigger),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(focus.hasPrimaryFocus, isTrue);
        expect(find.text('footer'), findsOneWidget);
      }

      await open();
      final rect = tester.getRect(find.byType(MSurface));
      expect(rect.left, tester.getTopLeft(trigger).dx);
      expect(rect.bottom, tester.getTopLeft(trigger).dy - 6);
      expect(rect.size, const Size(240, 180));
      final footer = tester.getCenter(find.text('footer'));
      await tester.drag(find.byType(ListView), const Offset(0, -230));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('footer')), footer);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(portal.isShowing, isFalse);
      expect(focus.hasPrimaryFocus, isTrue);
      await open();
      await tester.tapAt(
        tester.getCenter(find.text('footer')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(portal.isShowing, isFalse);
      await open();
      await tester.tap(find.text('outside'));
      await tester.pumpAndSettle();
      expect(outside, 1);
      expect(portal.isShowing, isFalse);
    },
  );
}
