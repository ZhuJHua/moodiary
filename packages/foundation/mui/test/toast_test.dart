import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('toast without a mounted host is a no-op', (tester) async {
    expect(() => toast.info(message: 'Hello'), returnsNormally);
    final task = toast.block();
    await task.done();
    await task.done();
  });

  testWidgets('task handles stay with their window', (tester) async {
    final first = GlobalKey<NavigatorState>();
    final second = GlobalKey<NavigatorState>();
    Widget window(GlobalKey<NavigatorState> key) => Expanded(
      child: MuiTestApp(
        navigatorKey: key,
        navigatorObservers: [MBlockingTaskObserver()],
        builder: (_, child) => MToastHost(navigatorKey: key, child: child!),
        home: const MScaffold(body: SizedBox.expand()),
      ),
    );
    final firstWindow = window(first);
    Widget windows({required bool both}) => Row(
      textDirection: TextDirection.ltr,
      children: [firstWindow, if (both) window(second)],
    );

    await tester.pumpWidget(windows(both: false));
    toast.info(message: 'First notice');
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
    MSnackbar.dismiss(second.currentState!.overlay!.context);
    await tester.pump();
    expect(find.text('Undo'), findsNothing);
    expect(find.text('First notice'), findsOneWidget);
  });

  testWidgets('a new toast replaces the current one', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MuiTestApp(
        navigatorKey: navigatorKey,
        builder: (_, child) =>
            MToastHost(navigatorKey: navigatorKey, child: child!),
        home: const MScaffold(body: SizedBox.expand()),
      ),
    );
    toast.info(message: 'Old');
    toast.error(message: 'New');
    await tester.pump();
    expect(find.text('Old'), findsNothing);
    final notice = find.text('New');
    final colors = tester.element(notice).theme.colors;
    expect(tester.widget<Text>(notice).style!.color, colors.onInverse);
    expect(
      tester.widget<Icon>(find.byIcon(LucideIcons.circleAlert)).color,
      colors.onInverse,
    );
    final panel = tester.widget<DecoratedBox>(
      find.ancestor(of: notice, matching: find.byType(DecoratedBox)).first,
    );
    expect((panel.decoration as ShapeDecoration).color, colors.inverse);
  });
}
