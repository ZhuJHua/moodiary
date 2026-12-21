import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MListTile', () {
    testWidgets('secondary action does not toggle the row switch', (
      tester,
    ) async {
      var changes = 0, actions = 0;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: Center(
            child: MListTile.switchTile(
              title: 'Memory',
              value: true,
              onChanged: (_) => changes++,
              secondaryTrailing: MButton(
                label: 'Manage',
                onPressed: () => actions++,
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getCenter(find.text('Manage')).dx,
        lessThan(tester.getCenter(find.byType(MSwitch)).dx),
      );
      await tester.tap(find.text('Manage'));
      await tester.pumpAndSettle();
      expect(actions, 1);
      expect(changes, 0);
      await tester.tap(find.text('Memory'));
      await tester.pumpAndSettle();
      expect(changes, 1);
    });
    testWidgets(
      'handles tap, long-press, and trailing accessory independently',
      (tester) async {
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
                onLongPress: () => calls.add('select'),
                trailing: MInkWell(
                  onTap: () => calls.add('more'),
                  child: const Text('More'),
                ),
              ),
            ),
          ),
        );

        await tester.longPress(find.text('Category'));
        await tester.tap(find.text('Category'));
        tester.semantics.tap(find.semantics.byLabel('More'));
        await tester.pumpAndSettle();
        expect(calls, ['select', 'open', 'more']);
      },
    );

    testWidgets(
      'pointer row reveals hoverActions on hover and keyboard focus',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: TargetPlatform.macOS,
            home: MScaffold(
              body: MListTile(
                title: 'Item',
                selected: true,
                onTap: () {},
                contextMenu: const [MMenuEntry(value: 0, label: 'Action')],
                hoverActions: const [Text('Action')],
                replaceSecondaryOnHover: true,
                secondaryTrailing: const Text('Value'),
                trailing: const Text('Handle'),
              ),
            ),
          ),
        );
        expect(find.text('Action'), findsNothing);
        expect(find.text('Value'), findsOneWidget);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(790, 590));
        await mouse.moveTo(tester.getCenter(find.text('Item')));
        await tester.pumpAndSettle();
        expect(find.text('Action'), findsOneWidget);
        expect(find.text('Value'), findsNothing);
        expect(find.text('Handle'), findsOneWidget);

        await mouse.removePointer();
        await tester.pumpAndSettle();
        expect(find.text('Action'), findsNothing);
        expect(find.text('Value'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.text('Action'), findsOneWidget);
        expect(find.text('Value'), findsNothing);
        expect(find.text('Handle'), findsOneWidget);
      },
    );
  });

  group('MListTile.checkbox & MListTile.radio', () {
    testWidgets(
      'checkbox row toggles via tap and keyboard with merged semantics and disabled state',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          var checked = false;
          final calls = <bool>[];
          Future<void> pump({bool enabled = true}) => tester.pumpWidget(
            MuiTestApp(
              home: MScaffold(
                body: StatefulBuilder(
                  builder: (context, setState) => MListTile.checkbox(
                    title: 'Clean cache',
                    subtitle: 'Temporary files',
                    value: checked,
                    onChanged: enabled
                        ? (value) {
                            calls.add(value);
                            setState(() => checked = value);
                          }
                        : null,
                  ),
                ),
              ),
            ),
          );

          await pump();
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
          await tester.tap(find.byType(MSelectMark));
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(calls, [true, false, true, false]);

          await pump(enabled: false);
          await tester.tap(find.text('Clean cache'));
          await tester.pump();
          expect(calls, [true, false, true, false]);
          expect(
            tester.getSemantics(find.byType(MListTile)),
            isSemantics(hasEnabledState: true, isEnabled: false),
          );
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'radio row selects on tap and navigates within RadioGroup via keyboard',
      (tester) async {
        final changes = <int?>[];
        var selected = 1;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            home: MScaffold(
              body: Center(
                child: StatefulBuilder(
                  builder: (context, setState) => RadioGroup<int>(
                    groupValue: selected,
                    onChanged: (next) {
                      changes.add(next);
                      setState(() => selected = next!);
                    },
                    child: Column(
                      children: [
                        MListTile.radio(value: 1, title: 'Option 1'),
                        MListTile.radio(value: 2, title: 'Option 2'),
                        MListTile.radio(
                          value: 3,
                          title: 'Locked',
                          enabled: false,
                        ),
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
            hasTapAction: true,
          ),
        );

        await tester.tap(find.text('Option 2'));
        await tester.pump();
        await tester.tap(find.text('Locked'), warnIfMissed: false);
        await tester.pump();
        expect(changes, [2]);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(changes, [2, 1, 2]);
      },
    );
  });
}
