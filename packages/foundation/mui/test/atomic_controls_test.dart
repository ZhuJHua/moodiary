import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

Future<void> _pump(WidgetTester tester, MuiDensity density, Widget child) =>
    tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [GlobalMuiLocalizations.delegate],
        theme: buildMuiTheme(brightness: .light, density: density),
        home: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  testWidgets('touch small button also responds outside its painted surface', (
    tester,
  ) async {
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
      const MuiDensity.touch(),
      SizedBox(
        width: 160,
        height: 56,
        child: MButton(label: 'Save', size: .sm, onPressed: () {}),
      ),
    );
    final ink = find.byType(MInkWell);
    expect(tester.getSize(ink), const Size(160, 56));
    expect(
      (tester.widget<MInkWell>(ink).shape! as RoundedRectangleBorder)
          .borderRadius,
      BorderRadius.circular(6),
    );
  });
  testWidgets(
    'a stretched pointer button keeps its design radius and keyboard ring',
    (tester) async {
      var calls = 0;
      await _pump(
        tester,
        const MuiDensity.pointer(),
        MInputScope(
          child: SizedBox(
            height: 56,
            child: MButton(label: 'Save', onPressed: () => calls++),
          ),
        ),
      );
      final ink = find.byType(MInkWell);
      expect(tester.getSize(ink).height, 56);
      expect(
        (tester.widget<MInkWell>(ink).shape! as RoundedRectangleBorder)
            .borderRadius,
        BorderRadius.circular(6),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final ring = find.byType(CompositedTransformFollower);
      expect(ring, findsOneWidget);
      expect(tester.getSize(ring).height, 64);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(calls, 1);
    },
  );
  testWidgets('pointer field clear follows hover and focus without growing', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'Diary');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    final field = MField(controller: controller, focusNode: focus);
    await _pump(tester, const MuiDensity.pointer(), field);
    final input = find.byType(TextField);
    final clear = find.byIcon(LucideIcons.x);
    expect(tester.getSize(input).height, 32);
    expect(clear, findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(input));
    await tester.pump();
    expect(clear, findsOneWidget);
    expect(tester.getSize(input).height, 32);
    focus.requestFocus();
    await tester.pump();
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(clear, findsOneWidget);
    focus.unfocus();
    await tester.pumpAndSettle();
    expect(clear, findsNothing);
    await mouse.removePointer();
    await _pump(tester, const MuiDensity.touch(), field);
    await tester.pumpAndSettle();
    expect(clear, findsOneWidget);
    expect(
      tester.widget<TextField>(input).decoration!.constraints!.minHeight,
      48,
    );
  });
  testWidgets(
    'macOS paints a centered 32 px pointer field and lays out a 48 px touch field',
    (tester) async {
      final controller = TextEditingController(text: 'Diary');
      addTearDown(controller.dispose);
      for (final error in [null, 'Required']) {
        await _pump(
          tester,
          const MuiDensity.pointer(),
          MField(controller: controller, errorText: error),
        );
        await tester.pumpAndSettle();
        final editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        final fill = InputDecorator.containerOf(editable.context)!;
        final line = editable.renderEditable;
        expect(fill.size.height, 32);
        expect(
          line.localToGlobal(line.size.center(Offset.zero)).dy,
          closeTo(fill.localToGlobal(fill.size.center(Offset.zero)).dy, 0.5),
        );
      }
      await _pump(
        tester,
        const MuiDensity.touch(),
        MField(controller: controller),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MField)).height, 48);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
  testWidgets('pointer chips and horizontal circle group use compact metrics', (
    tester,
  ) async {
    for (final size in MChipSize.values) {
      await _pump(
        tester,
        const MuiDensity.pointer(),
        MChip(label: 'Tag', size: size),
      );
      expect(
        tester.getSize(find.byType(MChip)).height,
        size == .small ? 24 : 28,
      );
      final label = tester.element(find.text('Tag'));
      expect(DefaultTextStyle.of(label).style.fontSize, 12);
      expect(
        tester.getTopLeft(find.text('Tag')).dx -
            tester.getTopLeft(find.byType(MChip)).dx,
        8,
      );
    }
    await _pump(
      tester,
      const MuiDensity.pointer(),
      const MCircleButtonGroup(
        axis: Axis.horizontal,
        items: [
          MCircleButtonItem(icon: Icon(LucideIcons.plus), tooltip: 'Add'),
          MCircleButtonItem(icon: Icon(LucideIcons.x), tooltip: 'Cancel'),
        ],
      ),
    );
    expect(tester.getSize(find.byType(MCircleButtonGroup)), const Size(89, 44));
    expect(
      IconTheme.of(tester.element(find.byIcon(LucideIcons.plus))).size,
      16,
    );
  });
  for (final density in [
    const MuiDensity.touch(),
    const MuiDensity.pointer(),
  ]) {
    test('Material defaults follow ${density.mode}', () {
      final theme = buildMuiTheme(brightness: .light, density: density);
      final pointer = density.mode == .pointer;
      for (final style in [
        theme.filledButtonTheme.style!,
        theme.textButtonTheme.style!,
        theme.elevatedButtonTheme.style!,
        theme.outlinedButtonTheme.style!,
        theme.iconButtonTheme.style!,
        theme.segmentedButtonTheme.style!,
      ]) {
        expect(
          (style.shape!.resolve({})! as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(pointer ? 6 : 8),
        );
        if (pointer) {
          expect(style.minimumSize!.resolve({})!.height, 32);
          expect(style.visualDensity, VisualDensity.standard);
          expect(
            style.padding!.resolve({}),
            const EdgeInsets.symmetric(horizontal: 12),
          );
        }
      }
      expect(
        (theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder)
            .borderRadius,
        BorderRadius.circular(pointer ? 6 : 8),
      );
      expect(
        (theme.popupMenuTheme.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(pointer ? 8 : 16),
      );
      final tooltip = theme.tooltipTheme.decoration! as BoxDecoration;
      expect(tooltip.borderRadius, BorderRadius.circular(6));
      if (pointer) {
        expect(
          tooltip.boxShadow,
          theme.extension<MuiTokens>()!.elevations.high,
        );
      }
    });
    testWidgets('${density.mode} segment corners share a center', (
      tester,
    ) async {
      for (final height in <double?>[null, 44]) {
        await _pump(
          tester,
          density,
          MSegmentGroup(
            height: height,
            children: [
              MSegment(
                selected: true,
                onTap: () {},
                semanticLabel: 'Mon',
                child: const Text('Mon'),
              ),
            ],
          ),
        );
        final boxes = tester
            .widgetList<Container>(
              find.descendant(
                of: find.byType(MSegmentGroup),
                matching: find.byType(Container),
              ),
            )
            .toList();
        final outer = MuiRadius.forHeight(height ?? density.controlMd);
        expect(
          (boxes.first.decoration! as BoxDecoration).borderRadius,
          BorderRadius.circular(outer),
        );
        expect(
          (boxes.last.decoration! as BoxDecoration).borderRadius,
          BorderRadius.circular(outer - (density.mode == .pointer ? 2 : 4)),
        );
      }
    });
    testWidgets('${density.mode} buttons use their design height and radius', (
      tester,
    ) async {
      for (final size in MButtonSize.values) {
        for (final variant in MButtonVariant.values) {
          var calls = 0;
          await _pump(
            tester,
            density,
            MButton(
              label: 'Save',
              icon: const Icon(LucideIcons.plus),
              onPressed: () => calls++,
              variant: variant,
              size: size,
            ),
          );
          final ink = find.byType(MInkWell);
          final shape =
              tester.widget<MInkWell>(ink).shape! as RoundedRectangleBorder;
          final height = size.heightFor(density);
          expect(tester.getSize(ink).height, height);
          expect(
            shape.borderRadius,
            BorderRadius.circular(MuiRadius.forHeight(height)),
          );
          await tester.tap(find.text('Save'));
          expect(calls, 1);
        }
      }
    });
    testWidgets('${density.mode} icon buttons honor size, shape and tooltip', (
      tester,
    ) async {
      for (final size in MIconButtonSize.values) {
        for (final shape in MIconButtonShape.values) {
          await _pump(
            tester,
            density,
            MIconButton(
              icon: const Icon(LucideIcons.plus),
              onPressed: () {},
              tooltip: 'Add',
              shortcut: const SingleActivator(LogicalKeyboardKey.keyA),
              size: size,
              shape: shape,
            ),
          );
          final ink = find.byType(MInkWell);
          final height = size == .sm ? density.controlSm : density.controlMd;
          expect(tester.getSize(ink), Size.square(height));
          final outline = tester.widget<MInkWell>(ink).shape;
          if (shape == .circle) {
            expect(outline, isA<CircleBorder>());
          } else {
            expect(
              (outline! as RoundedRectangleBorder).borderRadius,
              BorderRadius.circular(MuiRadius.forHeight(height)),
            );
          }
          expect(
            IconTheme.of(tester.element(find.byIcon(LucideIcons.plus))).size,
            density.icon,
          );
          expect(tester.widget<MTooltip>(find.byType(MTooltip)).message, 'Add');
        }
      }
    });
  }
  testWidgets('busy and disabled buttons ignore activation', (tester) async {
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
  });

  testWidgets(
    'weekday group has one tab stop and toggles only the focused day',
    (tester) async {
      final days = {1, 3, 5};
      final after = FocusNode();
      addTearDown(after.dispose);
      await _pump(
        tester,
        const MuiDensity.pointer(),
        Column(
          children: [
            StatefulBuilder(
              builder: (context, update) => MSegmentGroup(
                height: 32,
                children: [
                  for (var day = 1; day <= 7; day++)
                    MSegment(
                      selected: days.contains(day),
                      semanticLabel: '$day',
                      onTap: () => update(() {
                        if (!days.remove(day)) days.add(day);
                      }),
                      child: Text('$day'),
                    ),
                ],
              ),
            ),
            TextButton(
              focusNode: after,
              onPressed: () {},
              child: const Text('After'),
            ),
          ],
        ),
      );
      Future<void> key(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }

      await key(LogicalKeyboardKey.tab);
      await key(LogicalKeyboardKey.arrowRight);
      await key(LogicalKeyboardKey.arrowRight);
      expect(days, {1, 3, 5});
      await key(LogicalKeyboardKey.space);
      expect(days, {1, 5});
      await key(LogicalKeyboardKey.end);
      await key(LogicalKeyboardKey.space);
      expect(days, {1, 5, 7});
      await key(LogicalKeyboardKey.home);
      await key(LogicalKeyboardKey.space);
      expect(days, {5, 7});
      await key(LogicalKeyboardKey.tab);
      expect(after.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets('single selection follows keyboard focus', (tester) async {
    var selection = 2;
    await _pump(
      tester,
      const MuiDensity.pointer(),
      StatefulBuilder(
        builder: (context, update) => MSegmentedControl<int>(
          options: [
            for (var number = 1; number <= 3; number++)
              MSegmentOption(value: number, label: '$number'),
          ],
          selected: selection,
          onChanged: (value) => update(() => selection = value),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    for (final (key, expected) in [
      (LogicalKeyboardKey.arrowLeft, 1),
      (LogicalKeyboardKey.end, 3),
      (LogicalKeyboardKey.home, 1),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(selection, expected);
    }
  });
}
