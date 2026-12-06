import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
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
  testWidgets('Tab visits each setting once and activation toggles once', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MuiTestApp(
        home: MScaffold(
          body: Column(
            children: [
              MListTile.switchTile(
                title: 'Switch',
                value: false,
                onChanged: (_) => calls.add('switch'),
              ),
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
    for (final setting in ['switch', 'checkbox', 'next']) {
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
    expect(tester.widget<MInkWell>(find.byType(MInkWell)).onTap, isNull);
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
}
