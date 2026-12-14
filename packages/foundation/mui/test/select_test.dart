import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  const options = [
    MSelectOption(value: 'system', label: 'System'),
    MSelectOption(value: 'light', label: 'Light', subtitle: 'Bright theme'),
    MSelectOption(value: 'dark', label: 'Dark'),
    MSelectOption(value: 'locked', label: 'Locked', enabled: false),
  ];

  group('MSelect', () {
    testWidgets(
      'opens menu, shows subtitles, ignores disabled items, and picks value',
      (tester) async {
        var selected = 'system';
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            home: StatefulBuilder(
              builder: (context, setState) => Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: MSelect<String>(
                    value: selected,
                    options: options,
                    onChanged: (value) => setState(() => selected = value),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('System'));
        await tester.pumpAndSettle();
        expect(find.text('Bright theme'), findsOneWidget);
        expect(find.byIcon(LucideIcons.check), findsOneWidget);

        await tester.tap(find.text('Locked'));
        await tester.pumpAndSettle();
        expect(selected, 'system');

        await tester.tap(find.text('Light'));
        await tester.pumpAndSettle();
        expect(selected, 'light');
        expect(find.text('Light'), findsOneWidget);
      },
    );

    testWidgets('supports nullable option values', (tester) async {
      String? selected = 'work';
      var calls = 0;
      await tester.pumpWidget(
        MuiTestApp(
          home: StatefulBuilder(
            builder: (context, setState) => Center(
              child: MSelect<String?>(
                value: selected,
                options: const [
                  MSelectOption<String?>(value: null, label: 'All'),
                  MSelectOption<String?>(value: 'work', label: 'Work'),
                ],
                onChanged: (value) {
                  calls++;
                  setState(() => selected = value);
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Work'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(selected, isNull);
      expect(find.text('All'), findsOneWidget);
    });

    testWidgets('ignores stale results if trigger is disabled or removed', (
      tester,
    ) async {
      var enabled = true;
      var showTrigger = true;
      final picked = <String>[];
      late StateSetter rebuild;

      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Center(
                child: showTrigger
                    ? MSelect<String>(
                        value: 'system',
                        options: options,
                        onChanged: enabled ? picked.add : null,
                      )
                    : const SizedBox.shrink(),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      rebuild(() => enabled = false);
      await tester.pump();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(picked, isEmpty);

      rebuild(() => enabled = true);
      await tester.pump();
      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      rebuild(() => showTrigger = false);
      await tester.pump();
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(picked, isEmpty);
    });
  });

  group('MListTile.select', () {
    testWidgets('adapts between touch row tap and pointer MSelect trigger', (
      tester,
    ) async {
      var selected = 'system';
      Widget buildApp(MuiDensity density) => MuiTestApp(
        density: density,
        home: StatefulBuilder(
          builder: (context, setState) => MListGroup(
            children: [
              MListTile.select<String>(
                leading: const Icon(LucideIcons.moon),
                title: 'Theme',
                value: selected,
                options: options,
                onChanged: (value) => setState(() => selected = value),
              ),
            ],
          ),
        ),
      );

      await tester.pumpWidget(buildApp(const MuiDensity.touch()));
      await tester.tap(find.text('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(selected, 'dark');

      await tester.pumpWidget(buildApp(const MuiDensity.pointer()));
      expect(find.byType(MSelect<String>), findsOneWidget);
      await tester.tap(find.byType(MSelect<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(selected, 'light');
    });
  });
}
