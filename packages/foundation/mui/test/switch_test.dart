import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/basic/switch.dart' as control;
import 'package:mui/testing.dart';

final _switch = find.byType(control.MSwitch);
final _track = find
    .descendant(of: _switch, matching: find.byType(ClipRRect))
    .last;
final _thumb = find
    .descendant(of: _track, matching: find.byType(AnimatedContainer))
    .last;

double _position(WidgetTester tester) =>
    tester.getCenter(_thumb).dx - tester.getCenter(_track).dx;
double _ink(WidgetTester tester) {
  final colors = tester.element(_switch).theme.colors;
  final off = colors.fillStronger.r;
  return (_trackColor(tester).r - off) / (colors.accent.r - off);
}

Color _trackColor(WidgetTester tester) => tester
    .widget<ColoredBox>(
      find.descendant(of: _track, matching: find.byType(ColoredBox)).first,
    )
    .color;
BoxDecoration _thumbDecoration(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .descendant(of: _thumb, matching: find.byType(DecoratedBox))
                  .first,
            )
            .decoration
        as BoxDecoration;

Widget _host(
  Widget child, {
  MuiDensity density = const MuiDensity.touch(),
  MuiThemeData? theme,
  bool reduced = false,
  bool ticking = true,
  bool highContrast = false,
  TextDirection direction = TextDirection.ltr,
}) => MuiTestApp(
  theme: theme,
  density: density,
  home: MediaQuery(
    data: MediaQueryData(
      disableAnimations: reduced,
      highContrast: highContrast,
      textScaler: const TextScaler.linear(2),
      gestureSettings: const DeviceGestureSettings(touchSlop: 0),
    ),
    child: TickerMode(
      enabled: ticking,
      child: Directionality(
        textDirection: direction,
        child: Center(child: child),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'a commit reversed before the first tick stays at the latest value',
    (tester) async {
      Widget build(bool value) =>
          _host(control.MSwitch(value: value, onChanged: (_) {}));
      await tester.pumpWidget(build(false));
      await tester.pumpWidget(build(true));
      await tester.pumpWidget(build(false));
      await tester.pumpAndSettle();
      expect(_position(tester), -9);
      expect(_ink(tester), closeTo(0, .001));
    },
  );

  testWidgets(
    'synchronous commit and reversal retain spring position and velocity',
    (tester) async {
      var value = false;
      final calls = <bool>[];
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (_, update) => control.MSwitch(
              value: value,
              onChanged: (next) {
                calls.add(next);
                update(() => value = next);
              },
            ),
          ),
        ),
      );
      final start = _position(tester);
      await tester.tap(_switch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 35));
      final turning = _position(tester);
      expect(turning, inExclusiveRange(start, -start));
      await tester.tap(_switch);
      await tester.pump();
      expect(_position(tester), closeTo(turning, .001));
      await tester.pump(const Duration(milliseconds: 2));
      expect(_position(tester), greaterThan(turning));
      await tester.pumpAndSettle();
      expect(_position(tester), start);
      expect(_ink(tester), closeTo(0, .001));
      expect(calls, [true, false]);
    },
  );

  testWidgets(
    'busy scheduled at frame end previews the request on the next build',
    (tester) async {
      var busy = false;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (_, update) => control.MSwitch(
              value: false,
              busy: busy,
              onChanged: (_) => WidgetsBinding.instance.addPostFrameCallback(
                (_) => update(() => busy = true),
              ),
            ),
          ),
        ),
      );
      await tester.tap(_switch);
      await tester.pump();
      expect(_position(tester), -9);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(_position(tester), 9);
      expect(_ink(tester), closeTo(.4, .001));
    },
  );

  testWidgets(
    'rejected request without rebuild cannot preview an unrelated busy update',
    (tester) async {
      final calls = <bool>[];
      Widget build(bool value, bool busy) => _host(
        control.MSwitch(value: value, busy: busy, onChanged: calls.add),
      );
      await tester.pumpWidget(build(false, false));
      await tester.tap(_switch);
      await tester.pump();
      expect(_position(tester), -9);
      await tester.pump();
      expect(calls, [true]);
      expect(_position(tester), -9);
      await tester.pumpWidget(build(false, true));
      await tester.pump(const Duration(milliseconds: 500));
      expect(_position(tester), -9);
      expect(_ink(tester), closeTo(0, .001));
      expect(find.byType(MSpinner), findsOneWidget);
      await tester.pumpWidget(build(true, true));
      await tester.pump(const Duration(seconds: 1));
      expect(_position(tester), 9);
      expect(_ink(tester), closeTo(1, .001));
    },
  );

  for (final initial in [true, false]) {
    for (final accepted in [true, false]) {
      testWidgets(
        'local preview from $initial, concurrent value update, accepted=$accepted',
        (tester) async {
          var busy = false, value = initial;
          late StateSetter update;
          final calls = <bool>[];
          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  update = setState;
                  return control.MSwitch(
                    value: value,
                    busy: busy,
                    semanticLabel: 'Notifications',
                    onChanged: (next) {
                      calls.add(next);
                      update(() => busy = true);
                    },
                  );
                },
              ),
            ),
          );
          final start = _position(tester);
          await tester.tap(_switch);
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          expect(_position(tester), -start);
          expect(_ink(tester), closeTo(.4, .001));
          expect(
            tester.widget<MSpinner>(find.byType(MSpinner)).size,
            MSpinner.xs,
          );
          expect(find.bySemanticsLabel('Loading'), findsNothing);
          void checkSemantics() => expect(
            tester.getSemantics(_switch),
            matchesSemantics(
              label: 'Notifications',
              hasEnabledState: true,
              isEnabled: !busy,
              isFocusable: !busy,
              hasFocusAction: !busy,
              hasTapAction: !busy,
              hasToggledState: true,
              isToggled: value,
            ),
          );
          checkSemantics();
          await tester.tap(_switch);
          expect(calls, [!initial]);
          update(() => value = !initial);
          await tester.pump();
          checkSemantics();
          expect(_ink(tester), closeTo(.4, .001));
          update(() => value = initial);
          await tester.pump();
          expect(_position(tester), -start);
          update(() {
            busy = false;
            value = accepted ? !initial : initial;
          });
          await tester.pumpAndSettle();
          checkSemantics();
          expect(_position(tester), accepted ? -start : start);
          expect(_ink(tester), closeTo(value ? 1 : 0, .001));
          expect(find.byType(MSpinner), findsNothing);
        },
      );
    }
  }

  testWidgets(
    'disabling mid-drag settles to committed value and discards release',
    (tester) async {
      final calls = <bool>[];
      Widget build(bool enabled) => _host(
        control.MSwitch(value: false, onChanged: enabled ? calls.add : null),
      );
      await tester.pumpWidget(build(true));
      final drag = await tester.startGesture(tester.getCenter(_switch));
      await drag.moveBy(const Offset(15, 0));
      await tester.pump();
      expect(_position(tester), greaterThan(0));
      await tester.pumpWidget(build(false));
      await tester.pumpAndSettle();
      expect(_position(tester), -9);
      await tester.pumpWidget(build(true));
      await drag.up();
      expect(calls, isEmpty);
    },
  );

  for (final direction in TextDirection.values) {
    for (final speed in [299, 301]) {
      for (final initial in [false, true]) {
        testWidgets(
          '$direction drag from $initial at $speed px/s below midpoint',
          (tester) async {
            final calls = <bool>[];
            await tester.pumpWidget(
              _host(
                control.MSwitch(value: initial, onChanged: calls.add),
                direction: direction,
              ),
            );
            final sign =
                (direction == TextDirection.ltr ? 1 : -1) * (initial ? -1 : 1);
            expect(_position(tester), -sign * 9);
            final drag = await tester.startGesture(tester.getCenter(_thumb));
            for (var step = 1; step <= 5; step++) {
              await drag.moveBy(
                Offset(sign * speed * .005, 0),
                timeStamp: Duration(milliseconds: 5 * step),
              );
            }
            await drag.up(timeStamp: const Duration(milliseconds: 26));
            expect(calls, speed == 301 ? [!initial] : isEmpty);
          },
        );
      }
    }
  }
  for (final distance in [8.9, 9.1]) {
    testWidgets('slow drag to $distance of 18 logical pixels', (tester) async {
      final calls = <bool>[];
      await tester.pumpWidget(
        _host(control.MSwitch(value: false, onChanged: calls.add)),
      );
      final drag = await tester.startGesture(tester.getCenter(_thumb));
      await drag.moveBy(Offset(distance, 0));
      await drag.up();
      expect(calls, distance > 9 ? [true] : isEmpty);
    });
  }

  for (final pointer in [true, false]) {
    testWidgets('track, pressed thumb and hit area in pointer=$pointer', (
      tester,
    ) async {
      final requests = <bool>[];
      await tester.pumpWidget(
        _host(
          control.MSwitch(value: false, onChanged: requests.add),
          density: pointer
              ? const MuiDensity.pointer()
              : const MuiDensity.touch(),
        ),
      );
      expect(
        tester.getSize(_switch),
        pointer ? const Size(34, 24) : const Size(48, 48),
      );
      expect(
        tester.getSize(_track),
        pointer ? const Size(34, 20) : const Size(46, 28),
      );
      expect(tester.getSize(_thumb), Size.square(pointer ? 14 : 22));
      final start = tester.getTopLeft(_thumb);
      final press = await tester.startGesture(tester.getCenter(_thumb));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      expect(
        tester.getSize(_thumb),
        pointer ? const Size(18, 14) : const Size(26, 22),
      );
      expect(tester.getTopLeft(_thumb), start);
      await press.cancel();
      expect(requests, isEmpty);
      await tester.tapAt(
        tester.getRect(_switch).topCenter + const Offset(0, 1),
      );
      expect(requests, [true]);
    });
  }

  test('on thumb is white unless white misses 3:1 on the track', () {
    double ratio(Color a, Color b) {
      final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
      return math.max(x, y) / math.min(x, y);
    }

    for (final brightness in Brightness.values) {
      for (final seed in [null, ...kAccentSwatches]) {
        final colors = buildMuiTheme(
          brightness: brightness,
          accent: seed == null
              ? const MuiAccent.neutral()
              : MuiAccent.seeded(seed),
        ).colors;
        final thumb = control.onThumbColor(colors);
        final whiteClears = [
          colors.accent,
          colors.accentHover,
        ].every((track) => ratio(MColors.white, track) >= 3);
        expect(thumb, whiteClears ? MColors.white : colors.onAccent);
        for (final track in [colors.accent, colors.accentHover]) {
          expect(
            ratio(thumb, track),
            greaterThanOrEqualTo(3),
            reason: '$brightness $seed',
          );
        }
      }
    }
    final blue = buildMuiTheme(
      brightness: Brightness.light,
      accent: const MuiAccent.seeded(Color(0xFF0090FF)),
    ).colors;
    expect(control.onThumbColor(blue), MColors.white);
  });

  for (final brightness in Brightness.values) {
    for (final contrastLevel in [0.0, 1.0]) {
      for (final accent in [
        const MuiAccent.neutral(),
        const MuiAccent.seeded(Color(0xff3257ad)),
      ]) {
        testWidgets(
          '$brightness neutral=${accent.isNeutral} contrast=$contrastLevel switch colors',
          (tester) async {
            Widget build(bool value, bool enabled) => _host(
              control.MSwitch(value: value, onChanged: enabled ? (_) {} : null),
              highContrast: contrastLevel == 1,
              theme: buildMuiTheme(
                brightness: brightness,
                accent: accent,
                contrastLevel: contrastLevel,
              ),
            );
            await tester.pumpWidget(build(false, true));
            final theme = tester.element(_switch).theme;
            final colors = theme.colors;
            final thumb = brightness == Brightness.dark
                ? colors.textMuted
                : colors.thumb;
            final offTrack = !theme.isDark && contrastLevel == 1
                ? colors.border
                : colors.fillStronger;
            // Light mode's pale track relies on the thumb's shadow unless the
            // system asks for high contrast.
            final contrasted = theme.isDark || contrastLevel == 1;
            void expectContrast() {
              double luminance(Color c) =>
                  Color(c.toARGB32()).computeLuminance();
              final a = luminance(_thumbDecoration(tester).color!);
              final b = luminance(_trackColor(tester));
              expect(
                (math.max(a, b) + .05) / (math.min(a, b) + .05),
                greaterThanOrEqualTo(3),
              );
            }

            expect(_trackColor(tester), offTrack);
            expect(_thumbDecoration(tester).color, thumb);
            expect(_thumbDecoration(tester).boxShadow!.single.offset.dy, 1);
            if (contrasted) expectContrast();
            final mouse = await tester.createGesture(
              kind: PointerDeviceKind.mouse,
            );
            await mouse.addPointer();
            await mouse.moveTo(tester.getCenter(_switch));
            await tester.pumpAndSettle();
            expect(
              _trackColor(tester),
              Color.alphaBlend(
                colors.text.withValues(alpha: theme.states.hoverOpacity),
                offTrack,
              ),
            );
            if (contrasted) expectContrast();
            await tester.pumpWidget(build(true, true));
            await tester.pumpAndSettle();
            expect(_trackColor(tester), theme.colors.accentHover);
            expect(
              _thumbDecoration(tester).color,
              control.onThumbColor(colors),
            );
            expectContrast();
            await mouse.removePointer();
            await tester.pumpAndSettle();
            expect(_trackColor(tester), colors.accent);
            expectContrast();
            await tester.pumpWidget(build(true, false));
            await tester.pumpAndSettle();
            expect(
              _trackColor(tester),
              colors.text.withValues(
                alpha: theme.states.disabledContainerOpacity,
              ),
            );
            expect(
              _thumbDecoration(tester).color,
              colors.text.withValues(alpha: theme.states.disabledOpacity),
            );
          },
        );
      }
    }
  }

  testWidgets(
    'reduced motion snaps in flight, colors fade, busy ticker stops and resumes',
    (tester) async {
      Widget build(
        bool value, {
        bool busy = false,
        bool reduced = false,
        bool ticking = true,
      }) => _host(
        control.MSwitch(value: value, busy: busy, onChanged: (_) {}),
        reduced: reduced,
        ticking: ticking,
      );
      await tester.pumpWidget(build(false));
      await tester.pumpWidget(build(true));
      await tester.pump(const Duration(milliseconds: 30));
      expect(_position(tester), inExclusiveRange(-9, 9));
      await tester.pumpWidget(build(true, reduced: true));
      expect(_position(tester), 9);
      await tester.pumpAndSettle();
      final on = _trackColor(tester);
      await tester.pumpWidget(build(false, reduced: true));
      expect(_position(tester), -9);
      expect(_trackColor(tester), on);
      await tester.pump(const Duration(milliseconds: 75));
      final mid = _trackColor(tester);
      expect(mid, isNot(on));
      await tester.pump(const Duration(milliseconds: 75));
      expect(_trackColor(tester), isNot(mid));
      await tester.pumpWidget(build(false, busy: true, reduced: true));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(build(false, busy: true));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpWidget(build(false, busy: true, ticking: false));
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(build(false, busy: true));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets('busy preserves keyboard focus and ignores activation', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final calls = <bool>[];
    Widget build(bool busy) => _host(
      control.MSwitch(
        value: false,
        busy: busy,
        focusNode: focus,
        onChanged: busy ? null : calls.add,
      ),
    );
    await tester.pumpWidget(build(false));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpWidget(build(true));
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, [true]);
    await tester.pumpWidget(build(false));
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(calls, [true, true]);
  });

  testWidgets('autofocus, replacement focus node, Space and Enter', (
    tester,
  ) async {
    final first = FocusNode(), second = FocusNode();
    final calls = <bool>[];
    Widget build(FocusNode node) => _host(
      control.MSwitch(
        value: false,
        autofocus: true,
        focusNode: node,
        onChanged: calls.add,
      ),
    );
    await tester.pumpWidget(build(first));
    await tester.pump();
    expect(first.hasPrimaryFocus, isTrue);
    final ink = find.descendant(of: _switch, matching: find.byType(MInkWell));
    expect(tester.getRect(ink), tester.getRect(_track));
    expect(tester.widget<MInkWell>(ink).focusIndicator, MFocusIndicator.ring);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpWidget(build(second));
    second.requestFocus();
    await tester.pump();
    expect(second.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, [true, true]);
    await tester.pumpWidget(const SizedBox.shrink());
    first.dispose();
    second.dispose();
  });
}
