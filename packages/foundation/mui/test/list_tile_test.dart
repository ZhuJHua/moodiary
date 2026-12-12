import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'selected row paints soft accent and supplies text and icon defaults',
    (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          accent: MuiAccent.blue,
          density: const MuiDensity.pointer(),
          home: Center(
            child: MListTile(
              titleWidget: const Row(children: [Text('Title')]),
              subtitle: 'Description',
              trailing: const Text('Value'),
              leading: const Icon(LucideIcons.cloud),
              selected: true,
              onTap: () {},
            ),
          ),
        ),
      );
      final title = tester.element(find.text('Title'));
      final colors = title.theme.colors;
      expect(DefaultTextStyle.of(title).style.color, colors.onAccentSoft);
      expect(
        DefaultTextStyle.of(tester.element(find.text('Value'))).style.color,
        colors.onAccentSoft,
      );
      expect(
        tester.widget<Text>(find.text('Description')).style?.color,
        colors.onAccentSoft,
      );
      expect(
        IconTheme.of(tester.element(find.byIcon(LucideIcons.cloud))).color,
        colors.onAccentSoft,
      );
      final tile = find.byType(MListTile);
      Iterable<Color> backgrounds() => tester
          .widgetList<ColoredBox>(
            find.descendant(of: tile, matching: find.byType(ColoredBox)),
          )
          .map((box) => box.color);
      expect(backgrounds(), [colors.accentSoft]);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      addTearDown(mouse.removePointer);
      final position = tester.getCenter(find.text('Title'));
      await mouse.moveTo(position);
      await tester.pumpAndSettle();
      expect(backgrounds(), [colors.accentSoftHover]);
      await mouse.down(position);
      await tester.pumpAndSettle();
      expect(backgrounds(), [colors.accentSoftPressed]);
      await mouse.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('pressing and holding the row invokes only the long press', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MuiTestApp(
        home: MListTile(
          title: 'Place',
          onTap: () => calls.add('open'),
          onLongPress: () => calls.add('select'),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('Place')),
      isSemantics(
        label: 'Place',
        isButton: true,
        hasTapAction: true,
        hasLongPressAction: true,
      ),
    );
    await tester.longPress(find.text('Place'));
    await tester.tap(find.text('Place'));
    expect(calls, ['select', 'open']);
  });

  testWidgets('an actionable row and its accessory activate separately', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MuiTestApp(
        home: Center(
          child: MListTile(
            titleWidget: const Text(
              'Category',
              semanticsLabel: 'Diary category',
            ),
            subtitle: 'Five entries',
            onTap: () => calls.add('open'),
            trailing: MInkWell(
              onTap: () => calls.add('more'),
              child: const Text('More'),
            ),
          ),
        ),
      ),
    );
    for (final (text, label) in [
      ('Category', 'Diary category\nFive entries'),
      ('More', 'More'),
    ]) {
      expect(
        tester.getSemantics(find.text(text)),
        isSemantics(label: label, isButton: true, hasTapAction: true),
      );
      tester.semantics.tap(find.semantics.byLabel(label));
      await tester.pumpAndSettle();
    }
    expect(calls, ['open', 'more']);
  });

  testWidgets('Tab visits checkbox setting once and activation toggles once', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MuiTestApp(
        home: MScaffold(
          body: Column(
            children: [
              MListTile.checkbox(
                title: 'Checkbox',
                value: false,
                onChanged: (_) => calls.add('checkbox'),
              ),
              MListTile(title: 'Next', onTap: () => calls.add('next')),
            ],
          ),
        ),
      ),
    );
    for (final setting in ['checkbox', 'next']) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(calls, [setting]);
        calls.clear();
      }
    }
  });

  var selected = false;
  setUp(() => selected = false);

  Future<void> pumpTile(WidgetTester tester, {ValueChanged<bool>? onChanged}) =>
      tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: StatefulBuilder(
              builder: (context, setState) => MListTile.checkbox(
                title: 'Clean cache',
                subtitle: 'Temporary files',
                value: selected,
                onChanged: onChanged == null
                    ? null
                    : (value) => setState(() {
                        selected = value;
                        onChanged(value);
                      }),
              ),
            ),
          ),
        ),
      );

  MSelectMark mark(WidgetTester tester) =>
      tester.widget<MSelectMark>(find.byType(MSelectMark));

  testWidgets('row and round select mark toggle once per tap', (tester) async {
    final calls = <bool>[];
    await pumpTile(tester, onChanged: calls.add);
    final tile = tester.widget<MListTile>(find.byType(MListTile));
    expect(tile.leading, isNull);
    expect(find.semantics.byLabel('Clean cache\nTemporary files'), findsOne);
    expect(mark(tester).selected, isFalse);

    await tester.tap(find.text('Clean cache'));
    await tester.pump();
    expect(calls, [true]);
    expect(mark(tester).selected, isTrue);
    expect(find.byIcon(LucideIcons.check), findsOneWidget);

    await tester.tap(find.byType(MSelectMark));
    await tester.pump();
    expect(calls, [true, false]);
    expect(mark(tester).selected, isFalse);
  });

  testWidgets('null onChanged disables the row and dims the mark', (
    tester,
  ) async {
    await pumpTile(tester);
    expect(mark(tester).enabled, isFalse);
    await tester.tap(find.text('Clean cache'));
    await tester.pump();
    expect(mark(tester).selected, isFalse);
  });

  testWidgets('merged checkbox semantics include text, checked state and tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await pumpTile(tester, onChanged: (_) {});
      expect(
        tester.getSemantics(find.byType(MListTile)),
        matchesSemantics(
          label: 'Clean cache\nTemporary files',
          hasCheckedState: true,
          isChecked: false,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasFocusAction: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.text('Clean cache'));
      await tester.pump();
      expect(
        tester.getSemantics(find.byType(MListTile)),
        matchesSemantics(
          label: 'Clean cache\nTemporary files',
          hasCheckedState: true,
          isChecked: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasFocusAction: true,
          hasTapAction: true,
        ),
      );
      await pumpTile(tester);
      expect(
        tester.getSemantics(find.byType(MListTile)),
        matchesSemantics(
          label: 'Clean cache\nTemporary files',
          hasCheckedState: true,
          isChecked: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('radio row selects once and participates in group navigation', (
    tester,
  ) async {
    final changes = <int?>[];
    var radioSelected = 1;
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: MScaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) => RadioGroup<int>(
                groupValue: radioSelected,
                onChanged: (next) {
                  changes.add(next);
                  setState(() => radioSelected = next!);
                },
                child: Column(
                  children: [
                    for (final value in [1, 2])
                      MListTile.radio(value: value, title: 'Option $value'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('Option 2')),
      isSemantics(
        label: 'Option 2',
        hasCheckedState: true,
        isInMutuallyExclusiveGroup: true,
        isButton: false,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text('Option 2'));
    await tester.pump();
    RoundedSuperellipseBorder radioShape(String label) =>
        (tester
                        .widget<DecoratedBox>(
                          find
                              .ancestor(
                                of: find.text(label),
                                matching: find.byType(DecoratedBox),
                              )
                              .first,
                        )
                        .decoration
                    as ShapeDecoration)
                .shape
            as RoundedSuperellipseBorder;
    // Touch tap does not leave a painted focus ring.
    expect(radioShape('Option 2').side, BorderSide.none);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final theme = tester.element(find.text('Option 2')).theme;
    final colors = theme.colors;
    expect(
      radioShape('Option 2'),
      RoundedSuperellipseBorder(
        borderRadius: theme.containerBorderRadius(.group),
        side: BorderSide(color: colors.focus, width: theme.borders.focusRing),
      ),
    );
    expect(
      tester.widget<Text>(find.text('Option 2')).style?.color,
      colors.onAccent,
    );
    expect(
      tester.widget<Icon>(find.byIcon(LucideIcons.check)).color,
      colors.onAccent,
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Option 1')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('Option 1')).style?.color,
      colors.onAccent,
    );
    expect(
      tester.widget<Text>(find.text('Option 2')).style?.color,
      colors.text,
    );
    expect(radioShape('Option 2').side, BorderSide.none);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(changes, [2, 1]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(changes, [2, 1, 2]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(changes, [2, 1, 2, 1]);
    expect(
      tester.widget<Text>(find.text('Option 1')).style?.color,
      colors.onAccent,
    );
    expect(
      tester.widget<Text>(find.text('Option 2')).style?.color,
      colors.text,
    );
    // Tapping clears focus-visible and suppresses the ring.
    await tester.tap(find.text('Option 1'));
    await tester.pump();
    expect(radioShape('Option 1').side, BorderSide.none);

    // A disabled radio tile dims once at the row level without double-dimming
    // its select mark.
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: MScaffold(
          body: Center(
            child: RadioGroup<int>(
              groupValue: 1,
              onChanged: (_) {},
              child: MListTile.radio(value: 1, title: 'Locked', enabled: false),
            ),
          ),
        ),
      ),
    );
    final locked = find.text('Locked');
    final rowOpacity = tester.widget<Opacity>(
      find.ancestor(of: locked, matching: find.byType(Opacity)).first,
    );
    expect(
      rowOpacity.opacity,
      tester.element(locked).theme.states.disabledOpacity,
    );
    final markOpacity = tester.widget<Opacity>(
      find.descendant(
        of: find.byType(MSelectMark),
        matching: find.byType(Opacity),
      ),
    );
    expect(markOpacity.opacity, 1);
  });

  testWidgets('pointer row reveals actions on hover and keyboard focus', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        platform: TargetPlatform.macOS,
        home: MScaffold(
          body: MListTile(
            title: 'Item',
            selected: true,
            onTap: () {},
            trailing: const Text('Trailing'),
            hoverActions: const [Text('Action')],
            contextMenu: const [MMenuEntry(value: 0, label: 'Action')],
          ),
        ),
      ),
    );
    expect(find.text('Action'), findsNothing);
    final trailing = tester.getRect(find.text('Trailing'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(790, 590));
    await mouse.moveTo(tester.getCenter(find.text('Item')));
    await tester.pumpAndSettle();
    expect(find.text('Action'), findsOneWidget);
    expect(tester.getRect(find.text('Trailing')), trailing);
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(find.text('Action'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Action'), findsOneWidget);
  });
}
