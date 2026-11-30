import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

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
      MaterialApp(
        home: Scaffold(
          body: MShortcuts(
            commands: [
              MCommand(
                id: 'delete',
                label: 'Delete',
                activator: MKeys.plain(LogicalKeyboardKey.delete),
                onInvoke: () => invoked = true,
              ),
            ],
            child: TextField(controller: controller),
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(TextField));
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
        MaterialApp(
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

  testWidgets('a composing field keeps text keys and can invoke command-N', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var count = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MShortcuts(
            commands: [
              MCommand(
                id: 'new',
                label: 'New',
                activator: MKeys.primary(LogicalKeyboardKey.keyN),
                onInvoke: () => count++,
              ),
            ],
            child: TextField(controller: controller),
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(TextField));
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
        final theme = buildMuiTheme(brightness: Brightness.light);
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
          MuiTheme(
            data: theme,
            child: MaterialApp(
              theme: theme,
              localizationsDelegates: const [
                ...GlobalMaterialLocalizations.delegates,
                GlobalMuiLocalizations.delegate,
              ],
              builder: (context, child) => MShortcuts.root(
                commands: [conflict],
                child: dismissible
                    ? MShortcuts(commands: [conflict], child: child!)
                    : child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => MAlert.confirm(
                      context,
                      title: 'Confirm?',
                      barrierDismissible: dismissible,
                    ),
                    child: const Text('open'),
                  ),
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
