import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/text/selection_controls.dart';
import 'package:mui/src/components/text/selection_magnifier.dart';
import 'package:mui/testing.dart';

Widget _host(Widget child, {MuiDensity density = const MuiDensity.touch()}) =>
    MuiTestApp(density: density, home: child);

void main() {
  testWidgets('desktop selection area shows no handles on right click', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MuiTestApp(
        platform: TargetPlatform.macOS,
        home: Center(child: MSelectionArea(child: Text('Alpha Beta'))),
      ),
    );
    await tester.tapAt(
      tester.getTopLeft(find.text('Alpha Beta')) + const Offset(4, 4),
      buttons: kSecondaryButton,
      kind: .mouse,
    );
    await tester.pumpAndSettle();
    expect(find.byType(MTextSelectionMenu), findsOneWidget);
    final region = tester.widget<SelectableRegion>(
      find.byType(SelectableRegion),
    );
    expect(region.selectionControls.getHandleSize(20), Size.zero);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('handle artwork aligns with each text endpoint', (tester) async {
    final controls = MTextSelectionControls();
    const height = 32.0;
    for (final type in [
      TextSelectionHandleType.left,
      TextSelectionHandleType.right,
    ]) {
      await tester.pumpWidget(
        MuiTestApp(
          accent: .yellow,
          home: Center(
            child: Builder(
              builder: (context) => controls.buildHandle(context, type, height),
            ),
          ),
        ),
      );
      final handle = find
          .descendant(
            of: find.byType(GestureDetector),
            matching: find.byType(CustomPaint),
          )
          .last;
      final anchor = controls.getHandleAnchor(type, height);
      expect(tester.getSize(handle), controls.getHandleSize(height));
      final accent = tester.element(handle).theme.colors.accentText;
      final expected = paints;
      final start = type == TextSelectionHandleType.left;
      expected
        ..rect(
          rect: Rect.fromLTWH(
            anchor.dx - 1,
            anchor.dy - height - (start ? 6 : 0),
            2,
            height + 6,
          ),
          color: accent,
        )
        ..circle(
          x: anchor.dx,
          y: anchor.dy + (start ? -height - 6 : 6),
          radius: 6,
          color: accent,
        );
      expect(handle, expected);
    }
  });

  testWidgets('drag a visible knob in the editable overlay', (tester) async {
    final controller = TextEditingController(text: 'abcdefghijklmnop');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _host(
        Center(
          child: SizedBox(
            width: 500,
            child: EditableText(
              controller: controller,
              focusNode: focus,
              autofocus: true,
              style: const TextStyle(fontSize: 28),
              cursorColor: MColors.black,
              backgroundCursorColor: MColors.white,
              selectionControls: MTextSelectionControls(),
              showSelectionHandles: true,
            ),
          ),
        ),
      ),
    );
    final state = tester.state<EditableTextState>(find.byType(EditableText));
    const selection = TextSelection(baseOffset: 2, extentOffset: 6);
    state.userUpdateTextEditingValue(
      controller.value.copyWith(selection: selection),
      SelectionChangedCause.longPress,
    );
    await tester.pumpAndSettle();
    final render = state.renderEditable;
    final endpoint = render.getEndpointsForSelection(selection).last.point;
    final knob = render.localToGlobal(endpoint + const Offset(0, 6));
    final drag = await tester.startGesture(knob);
    await drag.moveBy(const Offset(25, 0));
    await drag.moveBy(const Offset(56, 0));
    await drag.up();
    await tester.pump();
    expect(controller.selection.baseOffset, selection.baseOffset);
    expect(
      controller.selection.extentOffset,
      greaterThan(selection.extentOffset),
    );
  });

  testWidgets(
    'password menu retains field focus and delegates Escape to the host',
    (tester) async {
      final controller = TextEditingController(text: 'password');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _host(
          Center(
            child: EditableText(
              controller: controller,
              focusNode: focus,
              autofocus: true,
              obscureText: true,
              groupId: Object(),
              style: const TextStyle(fontSize: 18),
              cursorColor: MColors.black,
              backgroundCursorColor: MColors.white,
              selectionControls: MTextSelectionControls(),
              contextMenuBuilder: (_, state) =>
                  MTextSelectionMenu.editable(state),
            ),
          ),
          density: const MuiDensity.pointer(),
        ),
      );
      final state = tester.state<EditableTextState>(find.byType(EditableText));
      state.userUpdateTextEditingValue(
        controller.value.copyWith(
          selection: const TextSelection(baseOffset: 1, extentOffset: 4),
        ),
        SelectionChangedCause.longPress,
      );
      state.showToolbar();
      await tester.pumpAndSettle();
      final labels = WidgetsLocalizations.of(state.context);
      expect(find.text(labels.copyButtonLabel), findsNothing);
      expect(find.text(labels.cutButtonLabel), findsNothing);
      expect(find.text(labels.selectAllButtonLabel), findsOneWidget);
      expect(focus.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text(labels.selectAllButtonLabel), findsNothing);
      expect(focus.hasPrimaryFocus, isTrue);
      state.showToolbar();
      await tester.pumpAndSettle();
      await tester.tap(find.text(labels.selectAllButtonLabel));
      await tester.pump();
      expect(
        controller.selection,
        const TextSelection(baseOffset: 0, extentOffset: 8),
      );
      expect(focus.hasPrimaryFocus, isTrue);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'button items can arrive later, supply labels and run callbacks',
    (tester) async {
      var calls = 0;
      var dismissals = 0;
      Future<void> show(List<ContextMenuButtonItem> buttons) =>
          tester.pumpWidget(
            _host(
              Builder(
                builder: (context) => MTextSelectionMenu.buttonItems(
                  context,
                  anchors: const TextSelectionToolbarAnchors(
                    primaryAnchor: Offset(100, 100),
                  ),
                  buttons: buttons,
                  groupId: EditableText,
                  onDismiss: () => dismissals++,
                ),
              ),
            ),
          );
      await show([]);
      expect(find.byType(MInkWell), findsNothing);
      await show([
        ContextMenuButtonItem(
          kind: .cut,
          label: 'Trim',
          onPressed: () => calls++,
        ),
        const ContextMenuButtonItem(kind: .copy, label: '', onPressed: null),
        const ContextMenuButtonItem(kind: .delete, onPressed: null),
        const ContextMenuButtonItem(kind: .liveTextInput, onPressed: null),
        const ContextMenuButtonItem(label: 'Extension', onPressed: null),
        const ContextMenuButtonItem(onPressed: null),
      ]);
      await tester.pumpAndSettle();
      for (final label in [
        'Trim',
        'Copy',
        'Delete',
        'Scan Text',
        'Extension',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.byType(MInkWell), findsNWidgets(5));
      expect(find.byIcon(LucideIcons.ellipsis), findsOneWidget);
      await tester.tap(find.text('Trim'));
      expect(calls, 1);
      expect(dismissals, 0);
    },
  );

  testWidgets(
    'touch menu flips around selection and scrolls to the last action',
    (tester) async {
      var selected = -1;
      Future<void> show(double top) async {
        await tester.pumpWidget(
          MuiTestApp(
            brightness: Brightness.dark,
            home: MTextSelectionMenu(
              anchorAbove: Offset(400, top),
              anchorBelow: Offset(400, top + 32),
              onDismiss: () {},
              items: [
                for (var index = 0; index < 25; index++)
                  (LucideIcons.copy, 'Item $index', () => selected = index),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(200);
      final panel = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.byType(SingleChildScrollView),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        (panel.decoration as ShapeDecoration).color,
        tester.element(find.byType(SingleChildScrollView)).theme.colors.raised,
      );
      expect(
        tester.getSemantics(find.text('Item 0')),
        isSemantics(label: 'Item 0', isButton: true, hasTapAction: true),
      );
      expect(tester.getBottomLeft(find.byType(SingleChildScrollView)).dy, 182);
      await show(20);
      expect(tester.getTopLeft(find.byType(SingleChildScrollView)).dy, 70);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(-1800, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Item 24'));
      expect(selected, 24);
    },
  );

  testWidgets('pointer menu uses one anchor and passes outside taps through', (
    tester,
  ) async {
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    var tapped = false;
    await tester.pumpWidget(
      _host(
        Stack(
          children: [
            Align(
              alignment: Alignment.bottomRight,
              child: GestureDetector(
                onTap: () => tapped = true,
                child: const Text('Outside'),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: visible,
              builder: (_, shown, _) => shown
                  ? MTextSelectionMenu(
                      anchorAbove: const Offset(100, 120),
                      items: [
                        (LucideIcons.copy, 'One', () {}),
                        (LucideIcons.copy, 'Two', () {}),
                      ],
                      onDismiss: () => visible.value = false,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
        density: const MuiDensity.pointer(),
      ),
    );
    expect(
      tester.getTopLeft(find.byType(SingleChildScrollView)),
      const Offset(100, 120),
    );
    expect(
      tester.getSemantics(find.text('One')),
      isSemantics(label: 'One', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getCenter(find.text('Two')).dy,
      greaterThan(tester.getCenter(find.text('One')).dy),
    );
    await tester.tap(find.text('Outside'));
    await tester.pump();
    expect(find.text('One'), findsNothing);
    expect(tapped, isTrue);
  });

  for (final reduce in [false, true]) {
    testWidgets(
      'magnifier tracks bounds, reappears and exits (reduce=$reduce)',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduce);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final controller = MagnifierController();
        MagnifierInfo infoAt(Offset point) => MagnifierInfo(
          globalGesturePosition: point,
          caretRect: const Rect.fromLTWH(35, 18, 2, 20),
          currentLineBoundaries: const Rect.fromLTWH(20, 18, 200, 20),
          fieldBounds: const Rect.fromLTWH(30, 0, 400, 50),
        );
        final info = ValueNotifier(infoAt(const Offset(-10, 8)));
        addTearDown(info.dispose);
        await tester.pumpWidget(_host(const Text('Field')));
        final context = tester.element(find.text('Field'));
        void show() => unawaited(
          controller.show(
            context: context,
            builder: (context) => mTextMagnifierConfiguration.magnifierBuilder(
              context,
              controller,
              info,
            )!,
          ),
        );
        show();
        await tester.pump();
        final lens = find.byType(RawMagnifier);
        double opacity() =>
            tester.widget<RawMagnifier>(lens).decoration.opacity;
        expect(opacity(), reduce ? 1 : 0);
        if (!reduce) {
          await tester.pump(const Duration(milliseconds: 90));
          expect(opacity(), inExclusiveRange(0, 1));
        }
        await tester.pumpAndSettle();
        expect(tester.getRect(lens), const Rect.fromLTWH(0, 0, 108, 54));
        expect(
          tester.getCenter(lens) +
              tester.widget<RawMagnifier>(lens).focalPointOffset,
          const Offset(30, 28),
        );
        unawaited(controller.hide());
        if (!reduce) {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 55));
          expect(opacity(), inExclusiveRange(0, 1));
          info.value = infoAt(const Offset(780, 200));
          await tester.pumpAndSettle();
          expect(opacity(), 1);
          expect(
            tester.getCenter(lens) +
                tester.widget<RawMagnifier>(lens).focalPointOffset,
            const Offset(220, 28),
          );
          unawaited(controller.hide());
        }
        await tester.pumpAndSettle();
        expect(lens, findsNothing);
        show();
        await tester.pumpAndSettle();
        expect(opacity(), 1);
        unawaited(controller.hide());
        await tester.pumpAndSettle();
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  testWidgets('collapsed caret handle has a 44px hit target below the line', (
    tester,
  ) async {
    final controls = MTextSelectionControls();
    const height = 24.0;
    var taps = 0;
    expect(controls.getHandleSize(height), const Size(44, 44));
    expect(
      controls.getHandleAnchor(TextSelectionHandleType.collapsed, height),
      const Offset(22, 0),
    );
    await tester.pumpWidget(
      _host(
        Center(
          child: Builder(
            builder: (context) => controls.buildHandle(
              context,
              TextSelectionHandleType.collapsed,
              height,
              () => taps++,
            ),
          ),
        ),
      ),
    );
    final handle = find
        .descendant(
          of: find.byType(GestureDetector),
          matching: find.byType(CustomPaint),
        )
        .last;
    expect(tester.getSize(handle), const Size(44, 44));
    final accent = tester.element(handle).theme.colors.accentText;
    expect(
      handle,
      paints..circle(
        x: 22,
        y: 8,
        radius: 5,
        color: accent,
        style: PaintingStyle.stroke,
        strokeWidth: 2,
      ),
    );
    await tester.tapAt(tester.getBottomRight(handle) - const Offset(2, 2));
    expect(taps, 1);
  });

  testWidgets(
    'pointer selection menu navigates with arrows, activates with Enter, and dismisses with Escape',
    (tester) async {
      final controller = TextEditingController(text: 'hello world');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      final invoked = <String>[];
      var dismissed = false;
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);

      await tester.pumpWidget(
        _host(
          Stack(
            children: [
              EditableText(
                controller: controller,
                focusNode: focus,
                autofocus: true,
                style: const TextStyle(fontSize: 16),
                cursorColor: MColors.black,
                backgroundCursorColor: MColors.white,
              ),
              ValueListenableBuilder(
                valueListenable: visible,
                builder: (_, shown, _) => shown
                    ? MTextSelectionMenu(
                        anchorAbove: const Offset(100, 120),
                        items: [
                          (LucideIcons.scissors, 'Cut', null),
                          (LucideIcons.copy, 'Copy', () => invoked.add('Copy')),
                          (
                            LucideIcons.clipboardPaste,
                            'Paste',
                            () => invoked.add('Paste'),
                          ),
                        ],
                        onDismiss: () {
                          dismissed = true;
                          visible.value = false;
                        },
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
          density: const MuiDensity.pointer(),
        ),
      );
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);

      // Unhighlighted Enter is ignored (does not invoke any item) and row states stay stable.
      final copyInk = find.ancestor(
        of: find.text('Copy'),
        matching: find.byType(MInkWell),
      );
      final pasteInk = find.ancestor(
        of: find.text('Paste'),
        matching: find.byType(MInkWell),
      );
      final copyState = tester.state(copyInk);
      final pasteState = tester.state(pasteInk);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(invoked, isEmpty);

      // ArrowDown skips disabled 'Cut' and lands on 'Copy'; next ArrowDown moves to 'Paste'.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(tester.state(copyInk), same(copyState));
      expect(tester.state(pasteInk), same(pasteState));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(tester.state(copyInk), same(copyState));
      expect(tester.state(pasteInk), same(pasteState));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(invoked, ['Paste']);
      expect(focus.hasPrimaryFocus, isTrue);

      // Home jumps to first enabled ('Copy'), Enter invokes it.
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(invoked, ['Paste', 'Copy']);

      // Escape dismisses without stealing field focus.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(dismissed, isTrue);
      expect(find.text('Copy'), findsNothing);
      expect(focus.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets('touch selection menu grows cleanly at large text scales', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        textScaler: const TextScaler.linear(2.5),
        home: MTextSelectionMenu(
          anchorAbove: const Offset(200, 200),
          anchorBelow: const Offset(200, 240),
          onDismiss: () {},
          items: [
            (LucideIcons.copy, 'Copy', () {}),
            (LucideIcons.clipboardPaste, 'Paste', () {}),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final size = tester.getSize(find.byType(SingleChildScrollView));
    expect(size.height, greaterThan(68));
  });
}
