import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: buildMuiTheme(brightness: .light),
  localizationsDelegates: const [GlobalMuiLocalizations.delegate],
  home: Scaffold(body: child),
);

void main() {
  for (final field in [false, true]) {
    Widget row(bool value, bool busy, ValueChanged<bool> change) => field
        ? MSwitchField(
            label: 'Alerts',
            value: value,
            busy: busy,
            onChanged: change,
          )
        : MListTile.switchTile(
            title: 'Alerts',
            value: value,
            busy: busy,
            onChanged: change,
          );
    final kind = field ? 'field' : 'list tile';
    final toggle = find.byType(MSwitch);
    final title = find.text('Alerts');

    testWidgets('$kind retains the same Tab stop through busy', (tester) async {
      final calls = <bool>[];
      Widget build(bool busy) => _host(row(false, busy, calls.add));
      await tester.pumpWidget(build(false));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus!;
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpWidget(build(true));
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.drag(toggle, const Offset(50, 0));
      expect(calls, [true]);
      await tester.pumpWidget(build(false));
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(calls, [true, true]);
    });

    testWidgets(
      '$kind forwards title and thumb to one preview and semantics node',
      (tester) async {
        var value = false, busy = false;
        late StateSetter update;
        final requests = <bool>[];
        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return row(value, busy, (next) {
                  requests.add(next);
                  update(() => busy = true);
                });
              },
            ),
          ),
        );
        void checkSemantics() {
          final node = find.bySemanticsLabel('Alerts');
          expect(node, findsOneWidget);
          final semantics = tester.getSemantics(node);
          expect(
            semantics,
            matchesSemantics(
              label: 'Alerts',
              hasEnabledState: true,
              isEnabled: !busy,
              isFocusable: !busy,
              hasFocusAction: !busy,
              hasToggledState: true,
              isToggled: value,
              hasTapAction: !busy,
            ),
          );
          expect(tester.getSemantics(toggle).id, semantics.id);
          semantics.visitChildren((child) {
            expect(child.isMergedIntoParent, isTrue);
            return true;
          });
        }

        checkSemantics();
        for (final target in [title, toggle]) {
          await tester.tap(target);
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          checkSemantics();
          final offset =
              tester.getCenter(find.byType(MSpinner)).dx -
              tester.getCenter(toggle).dx;
          expect(offset, value ? -10 : 10);
          await tester.tap(title);
          await tester.tap(toggle);
          expect(requests, value ? [true, false] : [true]);
          update(() {
            value = !value;
            busy = false;
          });
          await tester.pumpAndSettle();
          checkSemantics();
        }
      },
    );

    testWidgets('$kind has one Tab stop and one request per activation', (
      tester,
    ) async {
      final calls = <String>[];
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              row(false, false, (_) => calls.add('switch')),
              MListTile(title: 'Next', onTap: () => calls.add('next')),
            ],
          ),
        ),
      );
      for (final expected in ['switch', 'next']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(find.bySemanticsLabel('Alerts')),
          matchesSemantics(
            label: 'Alerts',
            hasEnabledState: true,
            isEnabled: true,
            hasToggledState: true,
            hasTapAction: true,
            isFocusable: true,
            isFocused: expected == 'switch',
            hasFocusAction: true,
          ),
        );
        for (final key in [
          LogicalKeyboardKey.space,
          LogicalKeyboardKey.enter,
        ]) {
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(calls, [expected]);
          calls.clear();
        }
      }
    });

    testWidgets('$kind horizontal drag wins once and vertical drag scrolls', (
      tester,
    ) async {
      final calls = <bool>[];
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _host(
          SizedBox(
            height: 200,
            child: ListView(
              controller: scroll,
              children: [
                row(false, false, calls.add),
                const SizedBox(height: 800),
              ],
            ),
          ),
        ),
      );
      await tester.drag(toggle, const Offset(50, 0));
      await tester.pumpAndSettle();
      expect(calls, [true]);
      expect(scroll.offset, 0);
      await tester.drag(toggle, const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      expect(calls, [true]);
    });
  }

  testWidgets(
    'ordinary tile with a trailing switch retains its independent action',
    (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(
        _host(
          MListTile(
            title: 'Manage alerts',
            onTap: () => calls.add('manage'),
            trailing: MSwitch(
              value: false,
              semanticLabel: 'Enable alerts',
              onChanged: (_) => calls.add('toggle'),
            ),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.text('Manage alerts')).id,
        isNot(tester.getSemantics(find.byType(MSwitch)).id),
      );
      for (final action in ['manage', 'toggle']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        expect(calls, [action]);
        calls.clear();
      }
    },
  );
}
