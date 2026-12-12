import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<void> _pump(WidgetTester tester) => tester.pumpWidget(
  MuiTestApp(
    density: const MuiDensity.pointer(),
    home: Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MTooltip(
            message: 'Search',
            shortcut: MKeys.primary(LogicalKeyboardKey.keyK),
            child: const Text('A'),
          ),
          MTooltip(
            message: 'Next',
            shortcut: MKeys.primary(LogicalKeyboardKey.keyK),
            child: const Text('B'),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('a named control can omit its duplicate tooltip semantics', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        home: MTooltip(
          message: 'Search',
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            label: 'Search',
            child: const SizedBox.square(dimension: 44),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Search'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Search'))
          .getSemanticsData()
          .tooltip,
      isEmpty,
    );
    await tester.longPress(find.byType(MTooltip));
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsOneWidget);
    expect(find.semantics.byLabel('Search'), findsOneWidget);
  });
  testWidgets('Tab shows the focused icon tooltip and leaves in one step', (
    tester,
  ) async {
    final next = FocusNode();
    addTearDown(next.dispose);
    await tester.pumpWidget(
      MuiTestApp(
        home: MScaffold(
          body: Row(
            children: [
              MTooltip(
                message: 'Search',
                child: MIconButton(
                  onPressed: () {},
                  icon: const Icon(LucideIcons.search),
                ),
              ),
              MInkWell(
                focusNode: next,
                onTap: () {},
                child: const Text('Next'),
              ),
            ],
          ),
        ),
      ),
    );
    final iconInk = find.descendant(
      of: find.byType(MIconButton),
      matching: find.byType(MInkWell),
    );
    final originalState = tester.state(iconInk);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Search', findRichText: true), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Search', findRichText: true), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(next.hasPrimaryFocus, isTrue);
    expect(find.text('Search', findRichText: true), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsNothing);
    expect(tester.state(iconInk), same(originalState));
  });

  testWidgets('focus show and dismiss preserves RawTooltipState identity', (
    tester,
  ) async {
    final next = FocusNode();
    addTearDown(next.dispose);
    await tester.pumpWidget(
      MuiTestApp(
        home: MScaffold(
          body: Row(
            children: [
              MTooltip(
                message: 'Search',
                child: MIconButton(
                  onPressed: () {},
                  icon: const Icon(LucideIcons.search),
                ),
              ),
              MInkWell(
                focusNode: next,
                onTap: () {},
                child: const Text('Next'),
              ),
            ],
          ),
        ),
      ),
    );
    final rawTooltip = find.byType(RawTooltip);
    final initialState = tester.state<RawTooltipState>(rawTooltip);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Search', findRichText: true), findsOneWidget);
    expect(tester.state<RawTooltipState>(rawTooltip), same(initialState));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Search', findRichText: true), findsNothing);
    expect(tester.state<RawTooltipState>(rawTooltip), same(initialState));
  });

  testWidgets('long tooltip wraps cleanly within maxWidth constraint', (
    tester,
  ) async {
    final longMessage = List.filled(20, 'Long tooltip text').join(' ');
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: Center(
          child: MTooltip(message: longMessage, child: const Text('Hover')),
        ),
      ),
    );
    await tester.longPress(find.text('Hover'));
    await tester.pumpAndSettle();
    final tooltipText = find.text(longMessage, findRichText: true);
    expect(tooltipText, findsOneWidget);
    final box = find
        .ancestor(of: tooltipText, matching: find.byType(Container))
        .first;
    expect(tester.getSize(box).width, lessThanOrEqualTo(280));
    expect(tester.getSize(box).height, greaterThan(32));
  });

  for (final height in [24.0, 96.0]) {
    testWidgets(
      'tooltip stays inside an offset nested overlay with a $height target',
      (tester) async {
        const bounds = ValueKey('nested overlay');
        const target = ValueKey('target');
        await tester.pumpWidget(
          MuiTestApp(
            home: Center(
              child: SizedBox(
                key: bounds,
                width: 180,
                height: 100,
                child: Overlay(
                  initialEntries: [
                    OverlayEntry(
                      builder: (_) => Align(
                        alignment: Alignment.bottomRight,
                        child: MTooltip(
                          message: 'Local hint',
                          child: SizedBox(
                            key: target,
                            width: 44,
                            height: height,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.longPress(find.byKey(target));
        await tester.pumpAndSettle();
        final overlay = tester.getRect(find.byKey(bounds));
        final hint = tester.getRect(
          find
              .ancestor(
                of: find.text('Local hint'),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(hint.top, greaterThanOrEqualTo(overlay.top));
        expect(hint.bottom, lessThanOrEqualTo(overlay.bottom));
        expect(hint.left, greaterThanOrEqualTo(overlay.left));
        expect(hint.right, lessThanOrEqualTo(overlay.right));
        if (height == 24) {
          expect(
            hint.bottom,
            lessThan(tester.getTopLeft(find.byKey(target)).dy),
          );
        }
      },
    );
  }
  for (final (gap, sameTooltip) in [(599, false), (601, false), (599, true)]) {
    testWidgets(
      'first hover waits 500ms, next hover after ${gap}ms (same tooltip: $sameTooltip)',
      (tester) async {
        await _pump(tester);
        final keys = defaultTargetPlatform == TargetPlatform.macOS
            ? '⌘K'
            : 'Ctrl+K';
        final first = find.text('Search  $keys');
        final second = find.text('Next  $keys');
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer();
        await mouse.moveTo(const Offset(10, 10));
        await tester.pump();
        await mouse.moveTo(tester.getCenter(find.text('A')));
        await tester.pump(const Duration(milliseconds: 499));
        expect(first, findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
        expect(first, findsOneWidget);
        await tester.pumpAndSettle();
        final theme = tester.element(first).theme;
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration ==
                    ShapeDecoration(
                      color: theme.colors.inverse,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(
                          MuiRadius.forHeight(24),
                        ),
                      ),
                      shadows: theme.elevations.high,
                    ),
          ),
          findsOneWidget,
        );
        await mouse.moveTo(const Offset(10, 10));
        for (
          var frames = 0;
          frames < 60 && first.evaluate().isNotEmpty;
          frames++
        ) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(first, findsNothing);
        await tester.pump(Duration(milliseconds: gap));
        final target = sameTooltip ? first : second;
        await mouse.moveTo(
          tester.getCenter(find.text(sameTooltip ? 'A' : 'B')),
        );
        await tester.pump();
        if (gap > 600 || sameTooltip) {
          expect(target, findsNothing);
          await tester.pump(const Duration(milliseconds: 499));
          expect(target, findsNothing);
          await tester.pump(const Duration(milliseconds: 1));
        }
        expect(target, findsOneWidget);
        await mouse.removePointer();
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );
  }

  testWidgets(
    'no input scope hides shortcut hints while keeping pointer density sizing',
    (tester) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFFFFFFFF),
          builder: (_, child) => MuiTheme(
            data: buildMuiTheme(
              brightness: Brightness.light,
              density: const MuiDensity.pointer(),
            ),
            child: child!,
          ),
          pageRouteBuilder: <T>(settings, builder) =>
              MPageRoute<T>(settings: settings, builder: builder),
          home: Center(
            child: MTooltip(
              message: 'Search',
              shortcut: MKeys.primary(LogicalKeyboardKey.keyK),
              child: const Text('A'),
            ),
          ),
        ),
      );
      expect(MInputScope.isScoped(tester.element(find.text('A'))), isFalse);
      await tester.longPress(find.text('A'));
      await tester.pumpAndSettle();
      final message = find.text('Search', findRichText: true);
      expect(message, findsOneWidget);
      expect(find.textContaining('Ctrl+K', findRichText: true), findsNothing);
      final container = tester.widget<Container>(
        find.ancestor(of: message, matching: find.byType(Container)).first,
      );
      expect(
        container.constraints,
        const BoxConstraints(minHeight: 24, maxWidth: 280),
      );
      expect(
        container.padding,
        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      );
      final decoration = container.decoration! as ShapeDecoration;
      expect(
        decoration.shape,
        RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(MuiRadius.forHeight(24)),
        ),
      );
      expect(decoration.shadows, tester.element(message).theme.elevations.high);
    },
  );

  testWidgets(
    'tooltip chrome follows density while shortcut visibility follows live input',
    (tester) async {
      // Touch density + mouse hover: touch sizing/no shadow, but shows shortcut.
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.touch(),
          platform: TargetPlatform.windows,
          home: Center(
            child: MTooltip(
              message: 'Search',
              shortcut: MKeys.primary(
                LogicalKeyboardKey.keyK,
                platform: TargetPlatform.windows,
              ),
              child: const Text('A'),
            ),
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('A')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      final hoverText = find.text('Search  Ctrl+K', findRichText: true);
      expect(hoverText, findsOneWidget);
      final touchContainer = tester.widget<Container>(
        find.ancestor(of: hoverText, matching: find.byType(Container)).first,
      );
      expect(
        touchContainer.constraints,
        const BoxConstraints(minHeight: 32, maxWidth: 280),
      );
      expect(
        touchContainer.padding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      );
      final touchDecoration = touchContainer.decoration! as ShapeDecoration;
      expect(
        touchDecoration.shape,
        RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(MuiRadius.forHeight(32)),
        ),
      );
      expect(touchDecoration.shadows, isNull);
      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      // Pointer density + touch long press: pointer sizing/shadow/font, no shortcut.
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          platform: TargetPlatform.windows,
          home: Center(
            child: MTooltip(
              message: 'Search',
              shortcut: MKeys.primary(
                LogicalKeyboardKey.keyK,
                platform: TargetPlatform.windows,
              ),
              child: const Text('A'),
            ),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(MTooltip),
          matching: find.byType(FocusableActionDetector),
        ),
        findsNothing,
      );
      await tester.longPress(find.text('A'));
      await tester.pumpAndSettle();
      final longPressText = find.text('Search', findRichText: true);
      expect(longPressText, findsOneWidget);
      expect(find.textContaining('Ctrl+K', findRichText: true), findsNothing);
      final pointerContainer = tester.widget<Container>(
        find
            .ancestor(of: longPressText, matching: find.byType(Container))
            .first,
      );
      expect(
        pointerContainer.constraints,
        const BoxConstraints(minHeight: 24, maxWidth: 280),
      );
      expect(
        pointerContainer.padding,
        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      );
      final pointerDecoration = pointerContainer.decoration! as ShapeDecoration;
      expect(
        pointerDecoration.shape,
        RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(MuiRadius.forHeight(24)),
        ),
      );
      expect(
        pointerDecoration.shadows,
        tester.element(longPressText).theme.elevations.high,
      );
      final rich = tester.widget<RichText>(longPressText);
      expect(rich.text.style?.fontSize, 12);
      expect(rich.text.style?.height, 16 / 12);
    },
  );

  for (final density in const [MuiDensity.touch(), MuiDensity.pointer()]) {
    testWidgets(
      '${density.mode.name} icon button tooltip opens on long press without tapping',
      (tester) async {
        var presses = 0;
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: MScaffold(
              body: Center(
                child: MIconButton(
                  tooltip: 'Star',
                  icon: const Icon(LucideIcons.star),
                  onPressed: () => presses++,
                ),
              ),
            ),
          ),
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(MIconButton)),
        );
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
        expect(find.text('Star'), findsOneWidget);
        await gesture.up();
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(presses, 0);
      },
    );
  }
}
