import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  testWidgets('menu button only forwards non-null results', (tester) async {
    final selections = <int?>[];
    var leafCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: MMenuButton<int?>(
            entries: [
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
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(selections, isEmpty);
    expect(leafCalls, 0);
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(selections, isEmpty);
    expect(leafCalls, 1);
  });

  testWidgets('submenu action can open a route after both menus close', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [GlobalMuiLocalizations.delegate],
        home: Text('Anchor'),
      ),
    );
    final anchor = tester.element(find.text('Anchor'));
    final events = <String>[];
    var anchorWasCurrent = false;
    late Future<bool?> alertResult;
    final result = MMenu.showAt<int>(
      anchor,
      const Offset(20, 20),
      entries: [
        MMenuEntry(
          value: 1,
          label: 'More',
          onSelected: () => events.add('parent'),
          submenu: [
            MMenuEntry(
              value: 2,
              label: 'Open',
              onSelected: () {
                events.add('leaf');
                anchorWasCurrent = ModalRoute.of(anchor)!.isCurrent;
                alertResult = MAlert.show<bool>(
                  anchor,
                  title: 'Continue?',
                  actions: const [MAction(label: 'Confirm', value: true)],
                );
              },
            ),
          ],
        ),
      ],
    ).then((value) => events.add('returned $value'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(events, isEmpty);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(events, ['leaf', 'returned 2']);
    expect(anchorWasCurrent, isTrue);
    await result;
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(await alertResult, isTrue);
    expect(ModalRoute.of(anchor)!.isCurrent, isTrue);
  });

  testWidgets('long dropdown reveals autofocus, wrapped focus and typeahead', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 180);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Text('Anchor')));
    final result = MMenu.show<int>(
      anchorContext: tester.element(find.text('Anchor')),
      entries: [
        for (var index = 0; index < 40; index++)
          MMenuEntry(value: index, label: 'Row $index'),
        const MMenuEntry(value: 40, label: 'Zebra'),
      ],
      selected: 40,
    );
    Future<void> expectVisibleFocus(String label) async {
      await tester.pumpAndSettle();
      final target = find.text(label).hitTestable();
      expect(target, findsOneWidget);
      expect(Focus.of(tester.element(target)).hasPrimaryFocus, isTrue);
    }

    await expectVisibleFocus('Zebra');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await expectVisibleFocus('Row 0');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ, character: 'z');
    await expectVisibleFocus('Zebra');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(await result, 40);
  });

  for (final (left, top, expected) in [
    (264.0, 180.0, const Rect.fromLTWH(220, 226, 168, 56)),
    (32.0, 760.0, const Rect.fromLTWH(32, 698, 168, 56)),
  ]) {
    testWidgets('touch menu placement for anchor at ($left, $top)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildMuiTheme(
            brightness: .light,
            density: const MuiDensity.touch(),
          ),
          home: Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                width: 80,
                height: 40,
                child: MMenuButton<int>(
                  entries: const [MMenuEntry(value: 1, label: 'One')],
                  onSelected: (_) {},
                  child: const Text('Menu'),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      final surface = find.byWidgetPredicate(
        (widget) => widget is Material && widget.type == MaterialType.card,
      );
      expect(tester.getRect(surface), expected);
    });
  }

  for (final pointer in [true, false]) {
    testWidgets(
      'menu shortcut with pointer=$pointer',
      (tester) async {
        int? selected;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildMuiTheme(
              brightness: Brightness.light,
              density: pointer
                  ? const MuiDensity.pointer()
                  : const MuiDensity.touch(),
            ),
            home: Center(
              child: MMenuButton<int>(
                entries: [
                  MMenuEntry(
                    value: 1,
                    label: 'Search all documents across every collection and folder',
                    shortcut: MKeys.primary(LogicalKeyboardKey.keyK),
                  ),
                  const MMenuEntry(value: 2, label: 'Search all documents'),
                ],
                onSelected: (value) => selected = value,
                child: const Text('Menu'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        final shortcut = find.text(
          defaultTargetPlatform == TargetPlatform.macOS ? '⌘K' : 'Ctrl+K',
        );
        final row = find
            .ancestor(of: shortcut, matching: find.byType(Row))
            .first;
        expect(tester.getTopRight(shortcut).dx, tester.getTopRight(row).dx);
        final label = find.text(
          'Search all documents across every collection and folder',
        );
        expect(tester.getSize(row).width, greaterThan(260));
        expect(
          tester.getTopLeft(shortcut).dx - tester.getTopRight(label).dx,
          closeTo(12, 0.01),
        );
        final plainRow = find
            .ancestor(
              of: find.text('Search all documents'),
              matching: find.byType(Row),
            )
            .first;
        expect(tester.widget<Row>(plainRow).children, hasLength(1));
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(selected, 1);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );
  }
}
