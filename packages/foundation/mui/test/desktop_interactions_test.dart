import 'dart:async';

import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/oklab.dart';
import 'package:mui/testing.dart';

Widget _host(Widget child, {MuiDensity density = const MuiDensity.pointer()}) =>
    MuiTestApp(
      density: density,
      home: MScaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: MInputScope(child: child),
        ),
      ),
    );

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'neutral filled button reacts to hover and press in $brightness',
      (tester) async {
        final theme = buildMuiTheme(brightness: brightness);
        await tester.pumpWidget(
          MuiTestApp(
            theme: theme,
            home: Center(
              child: MButton(label: 'Action', onPressed: () {}),
            ),
          ),
        );
        final button = find.byType(MButton);
        final surface = find.descendant(
          of: button,
          matching: find.byType(DecoratedBox),
        );
        Color? fill() =>
            (tester.widget<DecoratedBox>(surface).decoration as ShapeDecoration)
                .color;
        final idle = fill();
        expect(idle, theme.colors.accent);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(1, 1));
        await mouse.moveTo(tester.getCenter(button));
        await tester.pumpAndSettle();
        expect(fill(), theme.colors.accentHover);
        expect(fill(), isNot(idle));
        await mouse.removePointer();
        await tester.pumpAndSettle();
        expect(fill(), idle);

        final touch = await tester.startGesture(tester.getCenter(button));
        await tester.pumpAndSettle();
        expect(fill(), theme.colors.accentHover);
        expect(fill(), isNot(idle));
        await touch.up();
        await tester.pumpAndSettle();
        expect(fill(), idle);
      },
    );
  }

  testWidgets('primary action uses a contrasting solid fill when pressed', (
    tester,
  ) async {
    final theme = buildMuiTheme(
      brightness: .light,
      accent: const MuiAccent.seeded(Color(0xffb46060)),
    );
    await tester.pumpWidget(
      MuiTestApp(
        theme: theme,
        home: Center(
          child: MActionButton<void>(
            action: const MAction(label: 'Confirm', isPrimary: true),
            textStyle: null,
            height: 40,
            busy: false,
            enabled: true,
            onTap: () {},
          ),
        ),
      ),
    );
    final button = find.byType(MActionButton<void>);
    final surface = find.descendant(
      of: button,
      matching: find.byType(DecoratedBox),
    );
    final label = find.text('Confirm');
    final touch = await tester.startGesture(tester.getCenter(label));
    await tester.pumpAndSettle();
    final background =
        (tester.widget<DecoratedBox>(surface).decoration as BoxDecoration)
            .color!;
    final foreground = tester
        .widget<RichText>(
          find.descendant(of: label, matching: find.byType(RichText)),
        )
        .text
        .style!
        .color!;
    final overlay = tester
        .widget<MInkWell>(
          find.descendant(of: button, matching: find.byType(MInkWell)),
        )
        .overlayColor;
    expect(overlay, MColors.transparent);
    expect(background, theme.colors.accentHover);
    expect(foreground, theme.colors.onAccent);
    expect(
      contrastRatio(foreground.toARGB32(), background.toARGB32()),
      greaterThanOrEqualTo(4.5),
    );
    await touch.up();
    await tester.pumpAndSettle();
  });

  testWidgets('chip wheel and paging follow actual scroll extents', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 180,
          child: MChipBar<int>(
            items: List.generate(
              10,
              (index) => MChipData(value: index, label: 'Item $index'),
            ),
            selected: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final left = find.byIcon(LucideIcons.chevronLeft);
    final right = find.byIcon(LucideIcons.chevronRight);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(left, findsNothing);
    expect(right, findsOneWidget);
    final center = tester.getCenter(find.byType(ListView));
    await tester.sendEventToBinding(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 50)),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, 50);
    expect(left, findsOneWidget);
    await tester.tap(right);
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(50 + 180 * .8, .1));
    await tester.sendEventToBinding(
      PointerScrollEvent(position: center, scrollDelta: const Offset(30, 0)),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(80 + 180 * .8, .1));
    for (var page = 0; page < 12 && right.evaluate().isNotEmpty; page++) {
      await tester.tap(right);
      await tester.pumpAndSettle();
    }
    expect(right, findsNothing);
  });

  testWidgets('PIN accepts main and keypad digits and backspace', (
    tester,
  ) async {
    final pins = <String>[];
    await tester.pumpWidget(
      _host(LockPinPad(title: 'PIN', onCompleted: pins.add)),
    );
    await tester.pump();
    for (final key in [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.numpad9,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.numpad0,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.numpad4,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pump(kLockPinVerifyDelay);
    expect(pins, ['1034']);
  });

  testWidgets('editing, clearing or rejecting cancels pending PIN submission', (
    tester,
  ) async {
    final pins = <String>[];
    final controller = LockPinPadController();
    await tester.pumpWidget(
      _host(
        LockPinPad(title: 'PIN', controller: controller, onCompleted: pins.add),
      ),
    );
    await tester.pump();
    Future<void> enterPin() async {
      for (var index = 0; index < kPinLength; index++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      }
    }

    for (final cancel in [controller.clear, controller.reject]) {
      await enterPin();
      cancel();
      await tester.pump(kLockPinVerifyDelay);
      expect(pins, isEmpty);
    }
    await enterPin();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.pump(const Duration(milliseconds: 40));
    expect(pins, isEmpty);
    await tester.pump(kLockPinVerifyDelay);
    expect(pins, ['1112']);
  });

  testWidgets(
    'time fields validate on blur and Enter and step across midnight',
    (tester) async {
      var hour = 23;
      var minute = 55;
      var changes = 0;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (_, update) => MTimeWheel(
              hour: hour,
              minute: minute,
              onChanged: (nextHour, nextMinute) => update(() {
                hour = nextHour;
                minute = nextMinute;
                changes++;
              }),
            ),
          ),
        ),
      );
      final fields = find.byType(EditableText);
      await tester.enterText(fields.first, '99');
      await tester.tap(fields.last);
      await tester.pump();
      expect(tester.widget<EditableText>(fields.first).controller.text, '99');
      expect(find.text('Use 00–23'), findsOneWidget);
      expect(changes, 0);
      await tester.enterText(fields.first, '23');
      await tester.enterText(fields.last, '56');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect((hour, minute, changes), (23, 56, 1));
      await tester.tap(fields.last);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect((hour, minute), (0, 6));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect((hour, minute), (0, 5));
    },
  );

  testWidgets('swatch arrows move focus and Enter selects', (tester) async {
    final choices = <Color>[];
    await tester.pumpWidget(
      _host(
        MSwatchRow(selected: kColorSwatches.first, onSelected: choices.add),
      ),
    );
    expect(tester.getSize(find.byType(MInkWell).first), const Size.square(32));
    final inks = tester.widgetList<MInkWell>(find.byType(MInkWell)).toList();
    inks.first.focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(inks[1].focusNode!.hasPrimaryFocus, isTrue);
    expect(choices, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(choices, [kColorSwatches[1]]);
  });

  testWidgets('picker commits a keyboard-selected swatch on confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const SizedBox()));
    final result = MColorPicker.show(
      tester.element(find.byType(MScaffold)),
      initialColor: kColorSwatches.first,
    );
    await tester.pumpAndSettle();
    final swatches = find.descendant(
      of: find.byType(MSwatchRow),
      matching: find.byType(MInkWell),
    );
    tester.widget<MInkWell>(swatches.first).focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '525252',
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect((await result)?.toARGB32(), kColorSwatches[1].toARGB32());
  });

  testWidgets(
    'touch density tracks mouse and touch without losing list state',
    (tester) async {
      final key = GlobalKey<MRefreshState>();
      var calls = 0;
      await tester.pumpWidget(
        _host(
          MRefresh(
            key: key,
            onRefresh: () async {
              calls++;
              return null;
            },
            child: ListView(children: const [SizedBox(height: 900)]),
          ),
          density: const MuiDensity.touch(),
        ),
      );
      final list = find.byType(ListView);
      final original = tester.state<ScrollableState>(find.byType(Scrollable));
      final controller = tester
          .widget<CustomRefreshIndicator>(find.byType(CustomRefreshIndicator))
          .controller!;
      expect(controller.isRefreshEnabled, isTrue);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(list));
      await mouse.moveBy(const Offset(1, 0));
      await tester.pump();
      expect(controller.isRefreshEnabled, isFalse);
      final done = key.currentState!.refresh();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await done;
      expect(calls, 1);
      await tester.tap(list);
      await tester.pump();
      expect(controller.isRefreshEnabled, isTrue);
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)),
        same(original),
      );
      await mouse.removePointer();
    },
  );

  testWidgets(
    'pointer refresh ignores pulls and shares the indicator for F5 and callers',
    (tester) async {
      final key = GlobalKey<MRefreshState>();
      final pending = Completer<MRefreshOutcome?>();
      var calls = 0;
      await tester.pumpWidget(
        _host(
          MRefresh(
            key: key,
            onRefresh: () {
              calls++;
              return pending.future;
            },
            child: ListView(children: const [SizedBox(height: 900)]),
          ),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, 180));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(calls, 1);
      expect(find.byType(MSpinner), findsOneWidget);
      var complete = false;
      final refresh = key.currentState!.refresh().then((_) => complete = true);
      expect(complete, isFalse);
      pending.complete(null);
      await tester.pump();
      await tester.pumpAndSettle();
      await refresh;
      expect(calls, 1);
      expect(complete, isTrue);
      expect(find.byType(MSpinner), findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(calls, 2);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
