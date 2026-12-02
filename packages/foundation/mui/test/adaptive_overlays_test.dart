import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

Widget _host(Widget body, {TargetPlatform platform = TargetPlatform.macOS}) =>
    MaterialApp(
      theme: buildMuiTheme(
        brightness: .light,
        density: const MuiDensity.pointer(),
      ).copyWith(platform: platform),
      localizationsDelegates: const [
        ...GlobalMaterialLocalizations.delegates,
        GlobalMuiLocalizations.delegate,
      ],
      home: Scaffold(body: body),
    );

void main() {
  testWidgets('an expanded sheet stays anchored after its trigger is removed', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 700);
    addTearDown(tester.view.reset);
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    var completions = 0;
    await tester.pumpWidget(
      _host(
        Align(
          alignment: Alignment.centerRight,
          child: ValueListenableBuilder(
            valueListenable: visible,
            builder: (context, show, _) => show
                ? Builder(
                    builder: (context) => TextButton(
                      onPressed: () async {
                        await MSheet.show<void>(
                          context,
                          anchor: context,
                          builder: (_) => const Text('Anchored'),
                        );
                        completions++;
                      },
                      child: const Text('Anchor'),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Anchor'));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byType(MPopover));
    expect(rect.right, lessThanOrEqualTo(1000));
    visible.value = false;
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(MPopover)), rect);
    expect(completions, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(completions, 1);
  });

  testWidgets(
    'reorder handles appear on hover and unfurnished rows support Alt+arrows',
    (tester) async {
      final items = ['First', 'Second', 'Third'];
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => CustomScrollView(
              slivers: [
                MSliverReorderableSettingGroup<String>(
                  items: List.of(items),
                  itemBuilder: (_, item, handle) =>
                      MListTile(title: item, trailing: handle),
                  onReorder: (from, to) =>
                      setState(() => items.insert(to, items.removeAt(from))),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byIcon(LucideIcons.gripVertical).hitTestable(), findsNothing);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(790, 590));
      await mouse.moveTo(tester.getCenter(find.text('Second')));
      await tester.pumpAndSettle();
      expect(
        find.byIcon(LucideIcons.gripVertical).hitTestable(),
        findsOneWidget,
      );
      await mouse.removePointer();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(items, ['Second', 'First', 'Third']);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(items, ['First', 'Second', 'Third']);
    },
  );
  testWidgets(
    'context menu removes disabled groups and clamps to the overlay',
    (tester) async {
      await tester.pumpWidget(_host(const Text('anchor')));
      final anchor = tester.element(find.text('anchor'));
      const disabled = MMenuEntry(value: 0, label: 'Disabled', enabled: false);
      expect(
        await MMenu.showAt(
          anchor,
          Offset.zero,
          entries: [disabled, const MMenuDivider()],
        ),
        isNull,
      );
      final result = MMenu.showAt(
        anchor,
        const Offset(799, 599),
        entries: [
          disabled,
          const MMenuDivider(),
          const MMenuEntry(
            value: 1,
            label: 'Open',
            shortcut: SingleActivator(LogicalKeyboardKey.keyO, meta: true),
          ),
          const MMenuDivider(),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Disabled'), findsNothing);
      expect(find.byType(MDivider), findsNothing);
      expect(find.text('⌘O'), findsNothing);
      final item = tester.getRect(find.text('Open'));
      expect(item.right, lessThan(799));
      expect(item.bottom, lessThan(599));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await result, 1);
    },
  );

  testWidgets(
    'dropdown focuses selection and supports typeahead and submenu navigation',
    (tester) async {
      await tester.pumpWidget(_host(const Text('anchor')));
      final result = MMenu.show(
        anchorContext: tester.element(find.text('anchor')),
        selected: 2,
        entries: const [
          MMenuEntry(value: 1, label: 'Alpha'),
          MMenuEntry(value: 2, label: 'Beta'),
          MMenuEntry(
            value: 3,
            label: 'More',
            submenu: [MMenuEntry(value: 4, label: 'Child')],
          ),
        ],
      );
      await tester.pumpAndSettle();
      bool focused(String label) =>
          Focus.of(tester.element(find.text(label))).hasPrimaryFocus;
      expect(focused('Beta'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'a');
      await tester.pump();
      expect(focused('Alpha'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(focused('More'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(focused('Child'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(focused('More'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await result, 4);
    },
  );

  for (final platform in [
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.macOS,
  ]) {
    testWidgets(
      'destructive confirm on $platform preserves focus and action identity',
      (tester) async {
        final trigger = FocusNode();
        addTearDown(trigger.dispose);
        bool? result;
        await tester.pumpWidget(
          _host(
            Builder(
              builder: (context) => TextButton(
                autofocus: true,
                focusNode: trigger,
                onPressed: () async {
                  result = await MAlert.confirm(
                    context,
                    title: 'Delete file?',
                    cancelLabel: 'Cancel',
                    confirmLabel: 'Delete',
                    isDestructive: true,
                  );
                },
                child: const Text('Open'),
              ),
            ),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        final cancel = find.text('Cancel');
        expect(
          tester.getCenter(find.text('Delete')).dx <
              tester.getCenter(cancel).dx,
          platform == TargetPlatform.windows,
        );
        expect(Focus.of(tester.element(cancel)).hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          Focus.of(tester.element(find.text('Delete'))).hasPrimaryFocus,
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(Focus.of(tester.element(cancel)).hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(result, isFalse);
        expect(trigger.hasPrimaryFocus, isTrue);
      },
    );
  }

  testWidgets('pointer row reveals actions on hover and keyboard focus', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        MListTile(
          title: 'Item',
          selected: true,
          onTap: () {},
          hoverActions: const [Text('Action')],
        ),
      ),
    );
    expect(find.text('Action'), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(790, 590));
    await mouse.moveTo(tester.getCenter(find.text('Item')));
    await tester.pumpAndSettle();
    expect(find.text('Action'), findsOneWidget);
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(find.text('Action'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Action'), findsOneWidget);
  });
}
