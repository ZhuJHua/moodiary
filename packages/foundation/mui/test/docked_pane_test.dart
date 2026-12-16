import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _contentKey = ValueKey('content');
const _paneKey = ValueKey('pane');

Widget _host(
  Widget child, {
  MuiDensity density = const MuiDensity.pointer(),
  bool? disableAnimations,
  TextDirection? direction,
}) => MuiTestApp(
  density: density,
  disableAnimations: disableAnimations,
  builder: direction == null
      ? null
      : (_, child) => Directionality(textDirection: direction, child: child!),
  home: child,
);

void main() {
  testWidgets(
    'opening a narrow start pane and dismissing restores editor focus',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var collapsed = true;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => MDockedPane(
              side: .start,
              collapsed: collapsed,
              minContentWidth: 700,
              onOverlayDismiss: () => setState(() => collapsed = true),
              pane: const Text('panel'),
              child: Column(
                children: [
                  MField(focusNode: focus, autofocus: true),
                  MButton(
                    label: 'open',
                    onPressed: () => setState(() => collapsed = false),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      tester.widget<MButton>(find.byType(MButton)).onPressed!();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('panel')).dx, 8);
      expect(focus.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('panel'), findsNothing);
      expect(focus.hasFocus, isTrue);
    },
  );

  testWidgets(
    'narrow pane overlays full content, dismisses by Escape or scrim and docks on resize',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(880, 600);
      addTearDown(tester.view.reset);
      var dismissals = 0;
      Widget host() => _host(
        MDockedPane(
          minContentWidth: 680,
          width: 268,
          onOverlayDismiss: () => dismissals++,
          pane: const SizedBox.expand(key: _paneKey),
          child: const SizedBox.expand(key: _contentKey),
        ),
      );
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(_paneKey)),
        const Rect.fromLTWH(604, 8, 268, 584),
      );
      expect(tester.getSize(find.byKey(_contentKey)).width, 880);
      expect(find.byType(MSplitter), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(dismissals, 1);
      await tester.tapAt(const Offset(30, 100));
      await tester.pumpAndSettle();
      expect(dismissals, 2);
      tester.view.physicalSize = const Size(1100, 600);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(_contentKey)).width, 832);
      expect(find.byType(MSplitter), findsOneWidget);
    },
  );

  group('MDockedPane', () {
    testWidgets(
      'renders non-modal trailing and leading panes with density-specific backgrounds and preserves content focus',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(1000, 600);
        addTearDown(tester.view.reset);

        var contentTaps = 0;
        var paneTaps = 0;
        final contentFocus = FocusNode();
        final paneFocus = FocusNode();
        addTearDown(contentFocus.dispose);
        addTearDown(paneFocus.dispose);

        for (final density in const [
          MuiDensity.pointer(),
          MuiDensity.touch(),
        ]) {
          await tester.pumpWidget(
            _host(
              density: density,
              MDockedPane(
                side: .end,
                semanticLabel: 'Details',
                pane: SizedBox.expand(
                  key: _paneKey,
                  child: Center(
                    child: MInkWell(
                      focusNode: paneFocus,
                      onTap: () => paneTaps++,
                      child: const Text('PaneAction'),
                    ),
                  ),
                ),
                child: SizedBox.expand(
                  key: _contentKey,
                  child: Center(
                    child: MInkWell(
                      focusNode: contentFocus,
                      onTap: () => contentTaps++,
                      child: const Text('ContentAction'),
                    ),
                  ),
                ),
              ),
            ),
          );

          expect(
            tester.getRect(find.byKey(_contentKey)),
            const Rect.fromLTWH(0, 0, 740, 600),
          );
          expect(
            tester.getRect(find.byKey(_paneKey)),
            const Rect.fromLTWH(740, 0, 260, 600),
          );
          final theme = MuiTheme.of(tester.element(find.byType(MDockedPane)));
          final paneColorBox = tester.widget<ColoredBox>(
            find
                .ancestor(
                  of: find.byKey(_paneKey),
                  matching: find.byType(ColoredBox),
                )
                .first,
          );
          expect(
            paneColorBox.color,
            density.mode == .pointer
                ? theme.colors.background
                : theme.colors.fillSubtle,
          );
          expect(
            find.descendant(
              of: find.byType(MDockedPane),
              matching: find.byType(BlockSemantics),
            ),
            findsNothing,
          );
        }

        await tester.tap(find.text('ContentAction'));
        await tester.tap(find.text('PaneAction'));
        expect(contentTaps, 1);
        expect(paneTaps, 1);

        contentFocus.requestFocus();
        await tester.pump();
        expect(contentFocus.hasPrimaryFocus, isTrue);
        paneFocus.requestFocus();
        await tester.pump();
        expect(paneFocus.hasPrimaryFocus, isTrue);

        // Leading side places pane at start.
        await tester.pumpWidget(
          _host(
            const MDockedPane(
              side: .start,
              pane: SizedBox.expand(key: _paneKey, child: Text('Leading')),
              child: SizedBox.expand(key: _contentKey, child: Text('Body')),
            ),
          ),
        );
        expect(
          tester.getRect(find.byKey(_paneKey)),
          const Rect.fromLTWH(0, 0, 260, 600),
        );
        expect(
          tester.getRect(find.byKey(_contentKey)),
          const Rect.fromLTWH(260, 0, 740, 600),
        );
      },
    );

    testWidgets(
      'resizes trailing and leading panes via drag, keyboard, semantics, and double-tap reset within bounds',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(1000, 600);
        addTearDown(tester.view.reset);

        final widths = <double>[];
        await tester.pumpWidget(
          _host(
            MDockedPane(
              side: .end,
              minWidth: 220,
              maxWidth: 360,
              defaultWidth: 260,
              onWidthChanged: widths.add,
              pane: const SizedBox.expand(key: _paneKey),
              child: const SizedBox.expand(key: _contentKey),
            ),
          ),
        );

        final splitter = find.byType(MSplitter);
        // Dragging trailing splitter left widens the trailing pane.
        await tester.drag(splitter, const Offset(-60, 0));
        await tester.pump();
        expect(widths.last, greaterThan(260));
        final dragged = widths.last;

        // Focus splitter and resize with arrow keys.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(widths.last, dragged + MSplitter.keyboardStep);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(widths.last, dragged);

        // Semantics increase widens the trailing pane; decrease narrows it.
        final slider = find.semantics.byPredicate(
          (n) => n.flagsCollection.isSlider,
        );
        tester.semantics.increase(slider);
        await tester.pump();
        expect(widths.last, dragged + MSplitter.keyboardStep);
        tester.semantics.decrease(slider);
        await tester.pump();
        expect(widths.last, dragged);

        // Drag far past maxWidth clamps to 360.
        await tester.drag(splitter, const Offset(-400, 0));
        await tester.pump();
        expect(widths.last, 360);

        // Double-tap resets to defaultWidth (260).
        await tester.tap(splitter);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tap(splitter);
        await tester.pump(const Duration(milliseconds: 300));
        expect(widths.last, 260);

        // Drag far right clamps to minWidth (220).
        await tester.drag(splitter, const Offset(400, 0));
        await tester.pump();
        expect(widths.last, 220);

        // Leading side mirrors drag direction (drag right widens).
        widths.clear();
        await tester.pumpWidget(
          _host(
            MDockedPane(
              side: .start,
              minWidth: 220,
              maxWidth: 360,
              defaultWidth: 260,
              onWidthChanged: widths.add,
              pane: const SizedBox.expand(key: _paneKey),
              child: const SizedBox.expand(key: _contentKey),
            ),
          ),
        );
        await tester.drag(splitter, const Offset(60, 0));
        await tester.pump(const Duration(milliseconds: 400));
        expect(widths.last, greaterThan(260));
      },
    );

    testWidgets(
      'animates collapse/expand without inner overflow and respects reduced motion',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(1000, 600);
        addTearDown(tester.view.reset);

        Widget build({
          required bool collapsed,
          bool disableAnimations = false,
        }) {
          return _host(
            disableAnimations: disableAnimations,
            MDockedPane(
              collapsed: collapsed,
              pane: const Row(
                key: _paneKey,
                children: [
                  SizedBox(width: 120, child: Text('Label')),
                  SizedBox(width: 120, child: Text('Value')),
                ],
              ),
              child: const SizedBox.expand(key: _contentKey),
            ),
          );
        }

        await tester.pumpWidget(build(collapsed: false));
        expect(tester.getSize(find.byKey(_contentKey)).width, 740);

        await tester.pumpWidget(build(collapsed: true));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 65));
        final midContentWidth = tester.getSize(find.byKey(_contentKey)).width;
        expect(midContentWidth, greaterThan(740));
        expect(midContentWidth, lessThan(1000));
        expect(tester.takeException(), isNull);

        await tester.pumpAndSettle();
        expect(find.byKey(_paneKey), findsNothing);
        expect(tester.getSize(find.byKey(_contentKey)).width, 1000);

        // Re-expand animates smoothly back to 260.
        await tester.pumpWidget(build(collapsed: false));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final expandingContentWidth = tester
            .getSize(find.byKey(_contentKey))
            .width;
        expect(expandingContentWidth, greaterThan(740));
        expect(expandingContentWidth, lessThan(1000));
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byKey(_contentKey)).width, 740);

        // Reduced motion snaps immediately without intermediate frames.
        await tester.pumpWidget(
          build(collapsed: true, disableAnimations: true),
        );
        await tester.pump();
        expect(find.byKey(_paneKey), findsNothing);
        expect(tester.getSize(find.byKey(_contentKey)).width, 1000);
      },
    );

    testWidgets(
      'hides gracefully and reports via onFitsChanged when available width is too small',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final fitsLog = <bool>[];
        Future<void> show(double width) async {
          tester.view.physicalSize = Size(width, 600);
          await tester.pumpWidget(
            _host(
              MDockedPane(
                minWidth: 220,
                minContentWidth: 400,
                onFitsChanged: fitsLog.add,
                pane: const SizedBox.expand(key: _paneKey, child: Text('Pane')),
                child: const SizedBox.expand(
                  key: _contentKey,
                  child: Text('Body'),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await show(1000);
        expect(fitsLog, isEmpty);
        expect(find.byKey(_paneKey), findsOneWidget);
        expect(tester.getSize(find.byKey(_contentKey)).width, 740);

        // Below minWidth (220) + minContentWidth (400) = 620.
        await show(500);
        expect(fitsLog, [false]);
        expect(find.byKey(_paneKey), findsNothing);
        expect(tester.getSize(find.byKey(_contentKey)).width, 500);
        expect(tester.takeException(), isNull);

        // Expanding back restores pane and notifies true.
        await show(900);
        expect(fitsLog, [false, true]);
        expect(find.byKey(_paneKey), findsOneWidget);
        expect(tester.getSize(find.byKey(_contentKey)).width, 640);
      },
    );

    testWidgets('supports non-resizable mode and RTL mirroring', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(1000, 600);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          direction: TextDirection.rtl,
          const MDockedPane(
            side: .end,
            resizable: false,
            pane: SizedBox.expand(key: _paneKey),
            child: SizedBox.expand(key: _contentKey),
          ),
        ),
      );
      expect(find.byType(MSplitter), findsNothing);
      expect(find.byType(MDivider), findsOneWidget);
      // In RTL, trailing (end) side sits on the physical left.
      expect(
        tester.getRect(find.byKey(_paneKey)),
        const Rect.fromLTWH(0, 0, 260, 600),
      );
      expect(
        tester.getRect(find.byKey(_contentKey)),
        const Rect.fromLTWH(260, 0, 740, 600),
      );
    });
  });
}
