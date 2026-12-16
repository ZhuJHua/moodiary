import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<void> _pump(WidgetTester tester, MuiDensity density, Widget child) =>
    tester.pumpWidget(
      MuiTestApp(
        density: density,
        home: MScaffold(body: Center(child: child)),
      ),
    );

void main() {
  group('MButton & MIconButton', () {
    testWidgets('selected tool uses the navigation selection fill', (
      tester,
    ) async {
      await _pump(
        tester,
        const MuiDensity.pointer(),
        MIconButton(
          icon: const Icon(LucideIcons.panelRight),
          tone: .selected,
          onPressed: () {},
        ),
      );
      final ink = find.descendant(
        of: find.byType(MIconButton),
        matching: find.byType(MInkWell),
      );
      expect(
        tester.widget<MInkWell>(ink).backgroundColor,
        tester.element(ink).theme.colors.selected,
      );
    });

    testWidgets('activates on tap and keyboard Enter across variants', (
      tester,
    ) async {
      for (final variant in MButtonVariant.values) {
        var calls = 0;
        await _pump(
          tester,
          const MuiDensity.pointer(),
          MButton(label: 'Save', variant: variant, onPressed: () => calls++),
        );
        await tester.tap(find.text('Save'));
        expect(calls, 1, reason: '$variant tap');
      }

      var keyboardCalls = 0;
      await _pump(
        tester,
        const MuiDensity.pointer(),
        MButton(label: 'Submit', onPressed: () => keyboardCalls++),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(keyboardCalls, 1);
    });

    testWidgets(
      'busy and disabled buttons ignore tap and keyboard activation',
      (tester) async {
        var calls = 0;
        for (final busy in [true, false]) {
          await _pump(
            tester,
            const MuiDensity.pointer(),
            MButton(
              label: 'Save',
              busy: busy,
              onPressed: busy ? () => calls++ : null,
            ),
          );
          expect(find.byType(MSpinner), busy ? findsOneWidget : findsNothing);
          await tester.tap(find.text('Save'));
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          expect(calls, 0);
        }
      },
    );

    testWidgets(
      'small touch button expands hit target and pointer MIconButton honors diameter',
      (tester) async {
        var calls = 0;
        await _pump(
          tester,
          const MuiDensity.touch(),
          MButton(label: 'Save', size: .sm, onPressed: () => calls++),
        );
        final hit = tester.getRect(find.byType(MButton));
        expect(hit.height, 48);
        await tester.tapAt(hit.topCenter + const Offset(0, 2));
        expect(calls, 1);

        await _pump(
          tester,
          const MuiDensity.pointer(),
          MIconButton(
            diameter: 32,
            icon: const Icon(LucideIcons.plus),
            tooltip: 'Add',
            onPressed: () {},
          ),
        );
        expect(tester.getSize(find.byType(MIconButton)), const Size.square(32));
        expect(tester.widget<MTooltip>(find.byType(MTooltip)).message, 'Add');
      },
    );

    testWidgets('MIconButton owns tap and long-press across its touch target', (
      tester,
    ) async {
      final events = <String>[];
      await _pump(
        tester,
        const MuiDensity.touch(),
        GestureDetector(
          onLongPress: () => events.add('parent'),
          child: MIconButton(
            tone: .overlay,
            diameter: 36,
            onPressed: () => events.add('tap'),
            onLongPress: () => events.add('hold'),
            icon: const Icon(LucideIcons.info),
          ),
        ),
      );
      final button = find.byType(MIconButton);
      await tester.tap(button);
      await tester.longPress(button);
      await tester.longPressAt(tester.getTopLeft(button) + const Offset(2, 2));
      expect(events, ['tap', 'hold', 'hold']);
    });
  });

  group('MSlider', () {
    testWidgets(
      'steps, clamps, and announces formatted values via keyboard and semantics',
      (tester) async {
        var value = 2.0;
        final ends = <double>[];
        await _pump(
          tester,
          const MuiDensity.pointer(),
          StatefulBuilder(
            builder: (context, setState) => MSlider(
              min: 1,
              max: 4,
              divisions: 3,
              value: value,
              label: '$value',
              semanticFormatter: (v) => '${v.toInt()} days',
              onChanged: (next) => setState(() => value = next),
              onChangeEnd: ends.add,
            ),
          ),
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        for (final key in [
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.home,
          LogicalKeyboardKey.end,
        ]) {
          await tester.sendKeyEvent(key);
          await tester.pump();
        }
        final node = find.semantics
            .byPredicate((node) => node.value == '4 days')
            .evaluate()
            .single;
        expect(node.value, '4 days');
        node.owner!.performAction(node.id, SemanticsAction.decrease);
        await tester.pump();
        expect(ends, [3, 1, 4, 3]);
      },
    );

    testWidgets('drag reveals label while active and commits once on release', (
      tester,
    ) async {
      var value = 0.0;
      final starts = <double>[];
      final ends = <double>[];
      await _pump(
        tester,
        const MuiDensity.touch(),
        SizedBox(
          width: 200,
          child: StatefulBuilder(
            builder: (context, setState) => MSlider(
              value: value,
              divisions: 4,
              label: 'Level $value',
              onChangeStart: starts.add,
              onChanged: (next) => setState(() => value = next),
              onChangeEnd: ends.add,
            ),
          ),
        ),
      );
      final slider = find.byType(MSlider);
      double labelOpacity() => tester
          .widget<AnimatedOpacity>(
            find.ancestor(
              of: find.textContaining('Level'),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;

      expect(labelOpacity(), 0);
      final gesture = await tester.startGesture(
        tester.getCenter(slider) - const Offset(90, 0),
      );
      await gesture.moveBy(const Offset(40, 0));
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      expect(find.text('Level 0.5'), findsOneWidget);
      expect(labelOpacity(), 1);
      expect(starts, [0]);
      expect(ends, isEmpty);

      await gesture.up();
      await tester.pump();
      expect(ends, [0.5]);
      expect(labelOpacity(), 0);
    });

    testWidgets('tapping tick label selects division and clamps at max bound', (
      tester,
    ) async {
      var value = 1.0;
      await _pump(
        tester,
        const MuiDensity.touch(),
        SizedBox(
          width: 300,
          child: StatefulBuilder(
            builder: (context, setState) => MSlider(
              value: value,
              min: 1,
              max: 16,
              divisions: 15,
              tickLabel: (index) => const {0: '1', 7: '8', 15: '16'}[index],
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      );

      final sliderRect = tester.getRect(find.byType(MSlider));
      for (final label in ['1', '8', '16']) {
        final rect = tester.getRect(find.text(label));
        expect(rect.left, greaterThanOrEqualTo(sliderRect.left));
        expect(rect.right, lessThanOrEqualTo(sliderRect.right));
      }
      await tester.tapAt(tester.getCenter(find.text('8')));
      await tester.pumpAndSettle();
      expect(value, 8);

      await tester.tapAt(Offset(sliderRect.right - 1, sliderRect.center.dy));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(value, 16);
    });

    testWidgets('MSlider.compact leaves gestures and semantics to its parent', (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        const MuiDensity.touch(),
        Semantics(
          label: 'Playback',
          child: GestureDetector(
            onTap: () => taps++,
            behavior: HitTestBehavior.opaque,
            child: const MSlider.compact(value: 0.5),
          ),
        ),
      );
      await tester.tapAt(tester.getCenter(find.byType(MSlider)));
      expect(taps, 1);
      final node = tester.getSemantics(find.bySemanticsLabel('Playback'));
      expect(node.childrenCount, 0);
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.increase),
        isFalse,
      );
    });
  });

  group('MSeekLine', () {
    testWidgets('preview can lead playback without moving the played portion', (
      tester,
    ) async {
      await _pump(
        tester,
        const MuiDensity.pointer(),
        const SizedBox(
          width: 200,
          child: MSeekLine(
            value: .1,
            pressed: true,
            labelFraction: .85,
            label: '1:17',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.text('1:17')).dx,
        greaterThan(tester.getCenter(find.byType(MSeekLine)).dx),
      );
      expect(tester.widget<MSeekLine>(find.byType(MSeekLine)).value, .1);
    });

    testWidgets('shows time label only while pressed', (tester) async {
      Future<void> show(bool pressed) async {
        await _pump(
          tester,
          const MuiDensity.touch(),
          SizedBox(
            width: 200,
            child: MSeekLine(value: .5, pressed: pressed, label: '1:17'),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(false);
      expect(find.text('1:17'), findsNothing);
      await show(true);
      expect(find.text('1:17'), findsOneWidget);
      expect(find.byType(MSeekLine), paints..rsuperellipse());
      await show(false);
      expect(find.byType(MSeekLine), isNot(paints..rsuperellipse()));
    });
  });
}
