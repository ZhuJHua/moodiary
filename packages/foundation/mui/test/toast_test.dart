import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  testWidgets('toast without a mounted host is a no-op', (tester) async {
    expect(() => toast.info(message: 'Hello'), returnsNormally);
    expect(() => toast.loading(), returnsNormally);
    await toast.dismiss();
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
