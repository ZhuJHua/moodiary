import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _host(
  Widget child, {
  bool reduced = false,
  bool ticking = true,
  TextDirection direction = TextDirection.ltr,
}) => MuiTestApp(
  home: MediaQuery(
    data: MediaQueryData(
      disableAnimations: reduced,
      gestureSettings: const DeviceGestureSettings(touchSlop: 0),
    ),
    child: TickerMode(
      enabled: ticking,
      child: Directionality(
        textDirection: direction,
        child: MScaffold(body: Center(child: child)),
      ),
    ),
  ),
);

void main() {
  final toggle = find.byType(MSwitch);

  group('MSwitch', () {
    testWidgets(
      'toggles via tap and keyboard, ignores disabled/busy input, and preserves focus',
      (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        var value = false;
        var busy = false;
        var enabled = true;
        late StateSetter update;
        final calls = <bool>[];
        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return MSwitch(
                  value: value,
                  busy: busy,
                  focusNode: focus,
                  semanticLabel: 'Notifications',
                  onChanged: enabled && !busy
                      ? (next) {
                          calls.add(next);
                          setState(() => value = next);
                        }
                      : null,
                );
              },
            ),
          ),
        );

        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(calls, [true]);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(calls, [true, false, true]);

        update(() => busy = true);
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue);
        expect(find.byType(MSpinner), findsOneWidget);
        expect(
          tester.getSemantics(toggle),
          isSemantics(
            label: 'Notifications',
            hasEnabledState: true,
            isEnabled: false,
            hasToggledState: true,
            isToggled: true,
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.tap(toggle);
        expect(calls, [true, false, true]);

        update(() {
          busy = false;
          enabled = false;
        });
        await tester.pump();
        await tester.tap(toggle);
        expect(calls, [true, false, true]);
      },
    );

    testWidgets(
      'horizontal drag toggles across LTR/RTL and disabling mid-drag cancels release',
      (tester) async {
        for (final direction in TextDirection.values) {
          final calls = <bool>[];
          await tester.pumpWidget(
            _host(
              MSwitch(value: false, onChanged: calls.add),
              direction: direction,
            ),
          );
          await tester.drag(
            toggle,
            Offset(direction == TextDirection.ltr ? 40 : -40, 0),
          );
          await tester.pumpAndSettle();
          expect(calls, [true]);
        }

        final calls = <bool>[];
        Widget build(bool enabled) =>
            _host(MSwitch(value: false, onChanged: enabled ? calls.add : null));
        await tester.pumpWidget(build(true));
        final drag = await tester.startGesture(tester.getCenter(toggle));
        await drag.moveBy(const Offset(15, 0));
        await tester.pump();
        await tester.pumpWidget(build(false));
        await tester.pumpAndSettle();
        await tester.pumpWidget(build(true));
        await drag.up();
        expect(calls, isEmpty);
      },
    );

    testWidgets(
      'stops busy tickers on reduced motion, TickerMode, and dispose',
      (tester) async {
        Widget build({bool reduced = false, bool ticking = true}) => _host(
          MSwitch(value: false, busy: true, onChanged: (_) {}),
          reduced: reduced,
          ticking: ticking,
        );
        await tester.pumpWidget(build());
        expect(tester.binding.transientCallbackCount, greaterThan(0));
        await tester.pumpWidget(build(reduced: true));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.binding.transientCallbackCount, 0);
        await tester.pumpWidget(build());
        expect(tester.binding.transientCallbackCount, greaterThan(0));
        await tester.pumpWidget(build(ticking: false));
        expect(tester.binding.transientCallbackCount, 0);
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.binding.transientCallbackCount, 0);
      },
    );
  });

  group('MSwitchField & MListTile.switchTile', () {
    for (final isField in [false, true]) {
      final kind = isField ? 'MSwitchField' : 'MListTile.switchTile';
      Widget buildRow(bool value, bool busy, ValueChanged<bool> onChanged) =>
          isField
          ? MSwitchField(
              label: 'Alerts',
              value: value,
              busy: busy,
              onChanged: onChanged,
            )
          : MListTile.switchTile(
              title: 'Alerts',
              value: value,
              busy: busy,
              onChanged: onChanged,
            );

      testWidgets(
        '$kind merges semantics, toggles via label/keyboard, and blocks input while busy',
        (tester) async {
          var value = false, busy = false;
          late StateSetter update;
          final calls = <bool>[];
          await tester.pumpWidget(
            MuiTestApp(
              home: MScaffold(
                body: StatefulBuilder(
                  builder: (_, setState) {
                    update = setState;
                    return buildRow(value, busy, (next) {
                      calls.add(next);
                      update(() => busy = true);
                    });
                  },
                ),
              ),
            ),
          );
          final node = find.bySemanticsLabel('Alerts');
          expect(node, findsOneWidget);
          expect(tester.getSemantics(toggle).id, tester.getSemantics(node).id);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final focus = FocusManager.instance.primaryFocus!;
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(calls, [true]);
          expect(focus.hasPrimaryFocus, isTrue);

          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.tap(find.text('Alerts'));
          expect(calls, [true]);

          update(() {
            value = true;
            busy = false;
          });
          await tester.pumpAndSettle();
          await tester.tap(find.text('Alerts'));
          expect(calls, [true, false]);
        },
      );

      testWidgets('$kind horizontal drag toggles while vertical drag scrolls', (
        tester,
      ) async {
        final calls = <bool>[];
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              body: SizedBox(
                height: 200,
                child: ListView(
                  controller: scroll,
                  children: [
                    buildRow(false, false, calls.add),
                    const SizedBox(height: 800),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.drag(toggle, const Offset(50, 0));
        await tester.pumpAndSettle();
        expect(calls, [true]);
        expect(scroll.offset, 0);

        await tester.drag(toggle, const Offset(0, -80));
        await tester.pumpAndSettle();
        expect(scroll.offset, greaterThan(0));
        expect(calls, [true]);
      });
    }
  });
}
