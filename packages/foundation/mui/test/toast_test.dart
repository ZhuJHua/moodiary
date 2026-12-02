// ignore_for_file: deprecated_member_use_from_same_package

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  testWidgets('toast without a mounted host is a no-op', (tester) async {
    expect(() => toast.info(message: 'Hello'), returnsNormally);
    expect(() => toast.loading(), returnsNormally);
    await toast.dismiss();
    final task = toast.block();
    await task.done();
    await task.done();
  });

  testWidgets('task handles and legacy dismissal stay with their window', (
    tester,
  ) async {
    final first = GlobalKey<NavigatorState>();
    final second = GlobalKey<NavigatorState>();
    Widget window(GlobalKey<NavigatorState> key) => Expanded(
      child: MaterialApp(
        theme: buildMuiTheme(brightness: .light),
        localizationsDelegates: const [GlobalMuiLocalizations.delegate],
        navigatorKey: key,
        navigatorObservers: [MBlockingTaskObserver()],
        builder: (_, child) => MToastHost(navigatorKey: key, child: child!),
        home: const Scaffold(),
      ),
    );
    final firstWindow = window(first);
    Widget windows({required bool both}) => Row(
      textDirection: TextDirection.ltr,
      children: [firstWindow, if (both) window(second)],
    );

    await tester.pumpWidget(windows(both: false));
    toast.info(message: 'First notice');
    toast.loading(message: 'Legacy');
    await tester.pumpWidget(windows(both: true));
    final firstTask = MBlockingTask.run(
      first.currentState!.overlay!.context,
      label: 'First task',
    );
    toast.info(message: 'Second notice');
    final secondTask = toast.block(message: 'Second task');
    await tester.pump();
    expect(find.text('First notice'), findsNothing);
    expect(find.text('Second notice'), findsNothing);

    final legacyDone = toast.dismiss();
    await tester.pump();
    await legacyDone;
    expect(find.text('First task'), findsOneWidget);
    expect(find.text('Second task'), findsOneWidget);
    final firstDone = firstTask.done();
    await tester.pump();
    await firstDone;
    expect(find.text('First notice'), findsOneWidget);
    expect(find.text('Second notice'), findsNothing);
    final secondDone = secondTask.done();
    await tester.pump();
    await secondDone;
    expect(find.text('Second notice'), findsOneWidget);

    MSnackbar.show(
      second.currentState!.overlay!.context,
      message: 'Undoable',
      action: MSnackbarAction(label: 'Undo', onPressed: () {}),
    );
    await tester.pump();
    expect(find.text('Undo'), findsOneWidget);
    await toast.dismiss();
    await tester.pump();
    expect(find.text('Undo'), findsNothing);
    expect(find.text('First notice'), findsOneWidget);
  });

  testWidgets('dismiss closes nested loading before the current snackbar', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    final theme = buildMuiTheme(brightness: .light);
    await tester.pumpWidget(
      MuiTheme(
        data: theme,
        child: MaterialApp(
          theme: theme,
          localizationsDelegates: const [GlobalMuiLocalizations.delegate],
          navigatorKey: navigatorKey,
          navigatorObservers: [MBlockingTaskObserver()],
          builder: (_, child) =>
              MToastHost(navigatorKey: navigatorKey, child: child!),
          home: const Scaffold(),
        ),
      ),
    );
    toast.info(message: 'Old');
    toast.error(message: 'New');
    await tester.pump();
    expect(find.text('Old'), findsNothing);
    expect(find.byIcon(LucideIcons.circleAlert), findsOneWidget);
    toast.loading(message: 'First');
    toast.loading(message: 'Second');
    await tester.pump();
    expect(find.text('New'), findsNothing);
    expect(find.text('Second'), findsOneWidget);
    final second = toast.dismiss();
    await tester.pump();
    await second;
    expect(find.text('First'), findsOneWidget);
    final first = toast.dismiss();
    await tester.pump();
    await first;
    expect(find.text('First'), findsNothing);
    expect(find.text('New'), findsOneWidget);
    await toast.dismiss();
    await tester.pump();
    expect(find.text('New'), findsNothing);
  });
}
