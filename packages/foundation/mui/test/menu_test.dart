import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('pointer menu can show a count beside a checked option', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MuiTestApp(
        density: MuiDensity.pointer(),
        home: Center(child: Text('Menu')),
      ),
    );
    final closed = MMenu.show<int>(
      tester.element(find.text('Menu')),
      selected: 1,
      entries: const [
        MMenuEntry(value: 1, label: 'Travel', trailingText: '24'),
        MMenuEntry(value: 2, label: 'Compact', selected: true, checkOnly: true),
      ],
    );
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('24')).dx,
      greaterThan(tester.getCenter(find.text('Travel')).dx),
    );
    expect(find.byIcon(LucideIcons.check), findsNWidgets(2));
    final compact = tester.widget<MInkWell>(
      find.ancestor(of: find.text('Compact'), matching: find.byType(MInkWell)),
    );
    expect(compact.backgroundColor, MColors.transparent);
    await tester.tap(find.text('24'));
    await tester.pumpAndSettle();
    expect(await closed, 1);
  });

  bool focused(WidgetTester tester, String label) =>
      Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

  group('selection and dismissal', () {
    testWidgets('opens, selects item, and dismisses on outside tap or Escape', (
      tester,
    ) async {
      final selections = <int?>[];
      var leafCalls = 0;
      await tester.pumpWidget(
        MuiTestApp(
          home: Center(
            child: MMenuButton<int?>(
              entries: [
                const MMenuEntry(value: 1, label: 'Edit'),
                MMenuEntry(
                  value: null,
                  label: 'Clear',
                  onSelected: () => leafCalls++,
                ),
              ],
              onSelected: selections.add,
              child: const Text('Menu'),
            ),
          ),
        ),
      );

      // Select non-null value.
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(selections, [1]);
      expect(find.text('Edit'), findsNothing);

      // Null value invokes leaf callback without forwarding to onSelected.
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(selections, [1]);
      expect(leafCalls, 1);

      // Outside tap dismisses without selecting.
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsNothing);
      expect(selections, [1]);
    });

    testWidgets('disabled item keeps menuItem semantics and skips activation', (
      tester,
    ) async {
      await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
      var disabledCalls = 0;
      final result = MMenu.show<int>(
        tester.element(find.text('Anchor')),
        selected: 2,
        entries: [
          const MMenuEntry(value: 1, label: 'First'),
          MMenuEntry(
            value: 2,
            label: 'Unavailable',
            enabled: false,
            onSelected: () => disabledCalls++,
          ),
          const MMenuEntry(value: 3, label: 'Last'),
        ],
      );
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.text('Unavailable')),
        isSemantics(
          label: 'Unavailable',
          role: .menuItem,
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
          isFocusable: false,
        ),
      );
      await tester.tapAt(tester.getCenter(find.text('Unavailable')));
      await tester.pumpAndSettle();
      expect(find.text('Unavailable'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await result, 3);
      expect(disabledCalls, 0);
    });
  });

  group('keyboard navigation and MMenuHeader', () {
    testWidgets(
      'navigates with arrows, Home, End, type-ahead, and Escape while skipping headers',
      (tester) async {
        await tester.pumpWidget(
          const MuiTestApp(
            density: MuiDensity.pointer(),
            home: Center(child: Text('Anchor')),
          ),
        );
        final result = MMenu.show<int>(
          tester.element(find.text('Anchor')),
          selected: 2,
          entries: const [
            MMenuHeader('Empty Top'),
            MMenuDivider(),
            MMenuHeader('View'),
            MMenuEntry(value: 0, label: 'Disabled Top', enabled: false),
            MMenuEntry(value: 1, label: 'Alpha'),
            MMenuEntry(value: 2, label: 'Beta'),
            MMenuDivider(),
            MMenuHeader('Sort'),
            MMenuEntry(value: 3, label: 'Gamma'),
            MMenuEntry(value: 4, label: 'Disabled Bottom', enabled: false),
            MMenuHeader('Empty Bottom'),
          ],
        );
        await tester.pumpAndSettle();

        expect(find.text('Empty Top'), findsNothing);
        expect(find.text('Empty Bottom'), findsNothing);
        expect(find.text('View'), findsOneWidget);
        expect(find.text('Sort'), findsOneWidget);
        expect(focused(tester, 'Beta'), isTrue);

        // Modified keys are ignored by navigation and type-ahead.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'a');
        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(focused(tester, 'Beta'), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(focused(tester, 'Gamma'), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pump();
        expect(focused(tester, 'Alpha'), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pump();
        expect(focused(tester, 'Gamma'), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'a');
        await tester.pump();
        expect(focused(tester, 'Alpha'), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(await result, isNull);
      },
    );
  });

  group('submenus', () {
    testWidgets(
      'opens and closes via arrows and hover and closes all levels on select',
      (tester) async {
        await tester.pumpWidget(
          const MuiTestApp(
            density: MuiDensity.pointer(),
            home: Align(alignment: Alignment.topLeft, child: Text('Anchor')),
          ),
        );
        final events = <String>[];
        final result = MMenu.show<int>(
          tester.element(find.text('Anchor')),
          entries: [
            const MMenuEntry(value: 1, label: 'First'),
            MMenuEntry(
              value: 2,
              label: 'More',
              onSelected: () => events.add('parent'),
              submenu: [
                MMenuEntry(
                  value: 3,
                  label: 'Child',
                  onSelected: () => events.add('leaf'),
                ),
              ],
            ),
          ],
        );
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(focused(tester, 'Child'), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsNothing);
        expect(focused(tester, 'More'), isTrue);

        // Hover opens submenu; Escape dismisses submenu without reopening.
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(700, 500));
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.text('More')));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle(const Duration(milliseconds: 200));
        expect(find.text('Child'), findsNothing);

        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Child'));
        await tester.pumpAndSettle();
        expect(await result, 3);
        expect(events, ['leaf']);
        expect(find.text('First'), findsNothing);
      },
    );

    testWidgets('RTL mirrors submenu chevron and ArrowLeft/ArrowRight keys', (
      tester,
    ) async {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          builder: (_, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: const MScaffold(body: Center(child: Text('Anchor'))),
        ),
      );
      final result = MMenu.show<int>(
        tester.element(find.text('Anchor')),
        entries: const [
          MMenuEntry(
            value: 1,
            label: 'More',
            submenu: [MMenuEntry(value: 2, label: 'Child')],
          ),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.chevronLeft), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(focused(tester, 'Child'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
      expect(focused(tester, 'More'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await result, isNull);
    });
  });

  group('MMenu.showBuilder', () {
    testWidgets(
      'keeps menu open on closeOnSelect: false and rebuilds dynamic groups',
      (tester) async {
        var mode = 'timeline';
        var sort = 'newest';
        await tester.pumpWidget(
          const MuiTestApp(home: Center(child: Text('Anchor'))),
        );

        final closed = MMenu.showBuilder<void>(
          tester.element(find.text('Anchor')),
          alignEnd: true,
          builder: (_, rebuild) => [
            const MMenuHeader('View'),
            MMenuEntry<void>(
              value: null,
              label: 'Timeline',
              selected: mode == 'timeline',
              closeOnSelect: false,
              onSelected: () {
                mode = 'timeline';
                if (sort == 'edited') sort = 'newest';
                rebuild();
              },
            ),
            MMenuEntry<void>(
              value: null,
              label: 'Feed',
              selected: mode == 'feed',
              closeOnSelect: false,
              onSelected: () {
                mode = 'feed';
                rebuild();
              },
            ),
            const MMenuDivider(),
            const MMenuHeader('Sort'),
            MMenuEntry<void>(
              value: null,
              label: 'Newest',
              selected: sort == 'newest',
              closeOnSelect: false,
              onSelected: () {
                sort = 'newest';
                rebuild();
              },
            ),
            if (mode == 'feed')
              MMenuEntry<void>(
                value: null,
                label: 'Recently edited',
                selected: sort == 'edited',
                closeOnSelect: false,
                onSelected: () {
                  sort = 'edited';
                  rebuild();
                },
              ),
          ],
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(LucideIcons.check), findsNWidgets(2));
        expect(find.text('Recently edited'), findsNothing);

        await tester.tap(find.text('Feed'));
        await tester.pumpAndSettle();
        expect(find.text('Recently edited'), findsOneWidget);

        await tester.tap(find.text('Recently edited'));
        await tester.pumpAndSettle();
        expect(sort, 'edited');
        expect(find.text('Timeline'), findsOneWidget);

        await tester.tap(find.text('Timeline'));
        await tester.pumpAndSettle();
        expect(sort, 'newest');
        expect(find.text('Recently edited'), findsNothing);

        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(find.text('Timeline'), findsNothing);
        await closed;
      },
    );
  });
}
