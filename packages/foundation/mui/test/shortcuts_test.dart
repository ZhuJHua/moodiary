import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  final platforms = TargetPlatformVariant.all();
  Future<void> chord(
    WidgetTester tester,
    LogicalKeyboardKey modifier,
    LogicalKeyboardKey key,
  ) async {
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(modifier);
    await tester.pump();
  }

  testWidgets('primary modifier and platform label', (tester) async {
    final activator = MKeys.primary(LogicalKeyboardKey.keyN, shift: true);
    final apple = [
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    ].contains(defaultTargetPlatform);
    expect(activator.meta, apple);
    expect(activator.control, !apple);
    expect(MShortcuts.labelOf(activator), apple ? '⌘⇧N' : 'Ctrl+Shift+N');
    expect(() => MKeys.plain(LogicalKeyboardKey.keyN), throwsAssertionError);
  }, variant: platforms);

  testWidgets('window registration rejects bare text and editing keys', (
    tester,
  ) async {
    for (final key in [
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.backspace,
    ]) {
      await tester.pumpWidget(
        MShortcuts(
          commands: [
            MCommand(
              id: 'invalid',
              label: 'Invalid',
              activator: SingleActivator(key),
              onInvoke: () {},
            ),
          ],
          child: const SizedBox(),
        ),
      );
      expect(tester.takeException(), isAssertionError);
    }
  });

  testWidgets('Delete edits the focused field before a window delete command', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'ab');
    addTearDown(controller.dispose);
    var invoked = false;
    await tester.pumpWidget(
      MuiTestApp(
        home: MScaffold(
          body: MShortcuts(
            commands: [
              MCommand(
                id: 'delete',
                label: 'Delete',
                activator: MKeys.plain(LogicalKeyboardKey.delete),
                onInvoke: () => invoked = true,
              ),
            ],
            child: MField(controller: controller),
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(MField));
    controller.selection = const TextSelection.collapsed(offset: 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    expect(controller.text, 'b');
    expect(invoked, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    'nearest binding replaces the same id, including its old activator',
    (tester) async {
      final invoked = <String>[];
      MCommand command(
        String id,
        LogicalKeyboardKey key,
        String label, {
        bool enabled = true,
      }) => MCommand(
        id: id,
        label: label,
        activator: MKeys.plain(key),
        onInvoke: () => invoked.add(label),
        enabled: enabled,
      );
      final inner = command('new', LogicalKeyboardKey.f2, 'inner');
      await tester.pumpWidget(
        MuiTestApp(
          home: MShortcuts(
            commands: [
              command('new', LogicalKeyboardKey.f1, 'outer'),
              command('save', LogicalKeyboardKey.f3, 'save'),
              command('close', LogicalKeyboardKey.f4, 'close'),
            ],
            child: MShortcuts(
              commands: [
                inner,
                command(
                  'close',
                  LogicalKeyboardKey.f4,
                  'disabled',
                  enabled: false,
                ),
              ],
              child: Focus(
                autofocus: true,
                child: Builder(
                  builder: (context) {
                    expect(MShortcuts.lookup(context, 'new'), same(inner));
                    expect(MShortcuts.lookup(context, 'save')?.label, 'save');
                    return const SizedBox();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      for (final key in [
        LogicalKeyboardKey.f1,
        LogicalKeyboardKey.f2,
        LogicalKeyboardKey.f3,
        LogicalKeyboardKey.f4,
      ]) {
        await tester.sendKeyEvent(key);
      }
      expect(invoked, ['inner', 'save']);
    },
  );

  testWidgets('page commands work before anything takes focus', (tester) async {
    final invoked = <String>[];
    MCommand command(String id, LogicalKeyboardKey key) => MCommand(
      id: id,
      label: id,
      activator: SingleActivator(key, control: true),
      onInvoke: () => invoked.add(id),
    );
    await tester.pumpWidget(
      MuiTestApp(
        home: MShortcuts(
          commands: [command('page', LogicalKeyboardKey.keyK)],
          child: MShortcuts(
            commands: [command('pane', LogicalKeyboardKey.keyK)],
            child: Builder(
              builder: (context) => MButton(
                label: 'Open',
                onPressed: () => MAlert.notice(context, title: 'Notice'),
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> press() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    }

    await press();
    expect(invoked, ['page']);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await press();
    expect(invoked, ['page', 'pane']);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Notice'), findsOneWidget);
    await press();
    expect(invoked, ['page', 'pane']);
  });

  testWidgets('a hidden tab leaves unfocused commands to the visible one', (
    tester,
  ) async {
    final invoked = <String>[];
    MCommand command(String id, LogicalKeyboardKey key) => MCommand(
      id: id,
      label: id,
      activator: SingleActivator(key, control: true),
      onInvoke: () => invoked.add(id),
    );
    Widget tab(String name, List<MCommand> commands) =>
        MShortcuts(commands: commands, child: Text(name));
    await tester.pumpWidget(
      MuiTestApp(
        home: IndexedStack(
          index: 1,
          children: [
            tab('hidden', [
              command('hidden', LogicalKeyboardKey.keyK),
              command('only', LogicalKeyboardKey.keyJ),
            ]),
            tab('left', [command('left', LogicalKeyboardKey.keyK)]),
          ],
        ),
      ),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(invoked, ['left']);
  });

  testWidgets('one pane handles an unfocused shortcut two panes share', (
    tester,
  ) async {
    var invoked = 0;
    final command = MCommand(
      id: 'find',
      label: 'find',
      activator: const SingleActivator(LogicalKeyboardKey.keyF, control: true),
      onInvoke: () => invoked++,
    );
    await tester.pumpWidget(
      MuiTestApp(
        home: Row(
          children: [
            for (var pane = 0; pane < 2; pane++)
              MShortcuts(commands: [command], child: const Text('pane')),
          ],
        ),
      ),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(invoked, 1);
  });

  testWidgets('a nested route runs its own unfocused commands', (tester) async {
    final invoked = <String>[];
    MCommand command(String id, LogicalKeyboardKey key) => MCommand(
      id: id,
      label: id,
      activator: SingleActivator(key, control: true),
      onInvoke: () => invoked.add(id),
    );
    await tester.pumpWidget(
      MuiTestApp(
        home: MShortcuts(
          commands: [command('outer', LogicalKeyboardKey.keyJ)],
          child: Navigator(
            onGenerateRoute: (_) => MPageRoute<void>(
              builder: (_) => MShortcuts(
                commands: [command('inner', LogicalKeyboardKey.keyK)],
                child: const Text('inner'),
              ),
            ),
          ),
        ),
      ),
    );
    FocusScope.of(tester.element(find.text('inner'))).requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(invoked, ['inner', 'outer']);
  });

  testWidgets('a composing field keeps text keys and can invoke command-N', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var count = 0;
    await tester.pumpWidget(
      MuiTestApp(
        home: MScaffold(
          body: MShortcuts(
            commands: [
              MCommand(
                id: 'new',
                label: 'New',
                activator: MKeys.primary(LogicalKeyboardKey.keyN),
                onInvoke: () => count++,
              ),
            ],
            child: MField(controller: controller),
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(MField));
    const editing = TextEditingValue(
      text: 'ni',
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 0, end: 2),
    );
    tester.testTextInput.updateEditingValue(editing);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    expect(count, 0);
    await chord(tester, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyN);
    expect(count, 1);
    expect(controller.value, editing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  for (final dismissible in [true, false]) {
    testWidgets(
      'command-period honors MAlert barrierDismissible=$dismissible',
      (tester) async {
        final conflict = MCommand(
          id: 'period',
          label: 'Period',
          activator: const SingleActivator(
            LogicalKeyboardKey.period,
            meta: true,
          ),
          onInvoke: () => fail('Command-period invoked a command'),
        );
        await tester.pumpWidget(
          MuiTestApp(
            builder: (context, child) => MShortcuts.root(
              commands: [conflict],
              child: dismissible
                  ? MShortcuts(commands: [conflict], child: child!)
                  : child!,
            ),
            home: MScaffold(
              body: Builder(
                builder: (context) => MButton(
                  variant: .plain,
                  onPressed: () => MAlert.confirm(
                    context,
                    title: 'Confirm?',
                    barrierDismissible: dismissible,
                  ),
                  label: 'open',
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(find.text('Confirm?'), findsOneWidget);
        await chord(
          tester,
          LogicalKeyboardKey.metaLeft,
          LogicalKeyboardKey.period,
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Confirm?'),
          dismissible ? findsNothing : findsOneWidget,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  }
}
