import 'package:flutter/services.dart';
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

  testWidgets('MSelect opens anchored menu, shows subtitles, and picks value', (
    tester,
  ) async {
    String selected = 'system';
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

    expect(find.text('System'), findsOneWidget);
    final icon = tester.widget<Icon>(find.byIcon(LucideIcons.chevronsUpDown));
    expect(icon.size, 14);
    final ink = tester.widget<MInkWell>(find.byType(MInkWell));
    expect(ink.shape, isNull);
    expect(
      ink.borderRadius,
      BorderRadius.circular(
        MuiRadius.forHeight(const MuiDensity.pointer().controlMd),
      ),
    );

    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();

    expect(find.text('Bright theme'), findsOneWidget);
    expect(find.byIcon(LucideIcons.check), findsOneWidget);

    // Tapping disabled option does nothing.
    await tester.tap(find.text('Locked'));
    await tester.pumpAndSettle();
    expect(selected, 'system');

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(selected, 'light');
    expect(find.text('Light'), findsOneWidget);
  });

  testWidgets('MSelect supports nullable option values accurately', (
    tester,
  ) async {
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

  testWidgets('MListTile.select adapts to touch row tap and pointer pill', (
    tester,
  ) async {
    String selected = 'system';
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

    // Touch: whole row tappable, trailing chevronsUpDown indicator.
    await tester.pumpWidget(buildApp(const MuiDensity.touch()));
    expect(find.byIcon(LucideIcons.chevronsUpDown), findsOneWidget);
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(selected, 'dark');

    // Pointer: trailing filled MSelect rounded-rect trigger with chevronsUpDown.
    await tester.pumpWidget(buildApp(const MuiDensity.pointer()));
    expect(find.byType(MSelect<String>), findsOneWidget);
    expect(find.byIcon(LucideIcons.chevronsUpDown), findsOneWidget);
    expect(find.byIcon(LucideIcons.moon), findsNothing);
    await tester.tap(find.byType(MSelect<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(selected, 'light');
  });

  testWidgets(
    'MSelect filled and inline use G2 MuiRadius.forHeight, chevronsUpDown 14px, and focus ring',
    (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: MScaffold(
            body: Center(
              child: Column(
                mainAxisSize: .min,
                children: [
                  MSelect<String>(
                    value: 'system',
                    options: options,
                    onChanged: (_) {},
                  ),
                  MSelect<String>.inline(
                    value: 'light',
                    options: options,
                    onChanged: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final filledInk = tester.widget<MInkWell>(
        find.descendant(
          of: find.byType(MSelect<String>).first,
          matching: find.byType(MInkWell),
        ),
      );
      expect(filledInk.shape, isNull);
      expect(
        filledInk.borderRadius,
        BorderRadius.circular(
          MuiRadius.forHeight(const MuiDensity.pointer().controlMd),
        ),
      );
      final filledClip = tester.widget<ClipRSuperellipse>(
        find.descendant(
          of: find.byType(MSelect<String>).first,
          matching: find.byType(ClipRSuperellipse),
        ),
      );
      expect(filledClip.borderRadius, filledInk.borderRadius);

      final inlineInk = tester.widget<MInkWell>(
        find.descendant(
          of: find.byType(MSelect<String>).last,
          matching: find.byType(MInkWell),
        ),
      );
      expect(inlineInk.shape, isNull);
      expect(
        inlineInk.borderRadius,
        BorderRadius.circular(
          MuiRadius.forHeight(const MuiDensity.pointer().controlSm),
        ),
      );

      final icons = tester
          .widgetList<Icon>(find.byIcon(LucideIcons.chevronsUpDown))
          .toList();
      expect(icons, hasLength(2));
      for (final icon in icons) {
        expect(icon.size, 14);
      }

      // Keyboard Tab paints the concentric superellipse focus ring on filled MSelect.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final ring = find.byType(CompositedTransformFollower);
      expect(ring, findsOneWidget);
      final painter = find.descendant(
        of: ring,
        matching: find.byType(CustomPaint),
      );
      expect(painter, paints..rsuperellipse(strokeWidth: 2));
    },
  );

  testWidgets(
    'MSelect ignores stale results if trigger is disabled or removed',
    (tester) async {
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

      // Disabling trigger while menu is open prevents callback on selection.
      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      rebuild(() => enabled = false);
      await tester.pump();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(picked, isEmpty);

      // Removing trigger while menu is open does not throw or fire callback.
      rebuild(() => enabled = true);
      await tester.pump();
      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      rebuild(() => showTrigger = false);
      await tester.pump();
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(picked, isEmpty);
    },
  );

  testWidgets(
    'MSelect binds picked value to displayed option when list reorders',
    (tester) async {
      final mutable = [
        const MSelectOption(value: 'a', label: 'Alpha'),
        const MSelectOption(value: 'b', label: 'Beta'),
      ];
      String? chosen = 'a';

      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: StatefulBuilder(
            builder: (context, setState) => Center(
              child: MSelect<String>(
                value: chosen,
                options: mutable,
                onChanged: (value) => setState(() => chosen = value),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Alpha'));
      await tester.pumpAndSettle();
      // Mutate caller list order in place while menu is open.
      mutable
        ..clear()
        ..addAll(const [
          MSelectOption(value: 'b', label: 'Beta'),
          MSelectOption(value: 'a', label: 'Alpha'),
        ]);
      await tester.tap(find.text('Beta'));
      await tester.pumpAndSettle();
      expect(chosen, 'b');
    },
  );

  testWidgets('MMenu.show renders optional muted title caption above items', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        home: Builder(
          builder: (context) => MButton(
            label: 'Open',
            onPressed: () => MMenu.show<int>(
              context,
              title: 'Session only',
              entries: const [MMenuEntry(value: 1, label: 'Auto')],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Session only'), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget);
  });
}
