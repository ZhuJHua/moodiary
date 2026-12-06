import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('full-screen route and flying Hero inherit readable body text', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    const hero = Hero(tag: 'caption', child: Text('Caption'));
    await tester.pumpWidget(
      MuiTestApp(
        navigatorKey: navigator,
        builder: (_, child) =>
            MAdaptiveRoot(onDensityChanged: (_) {}, child: child!),
        home: const MScaffold(
          body: Align(alignment: Alignment.topLeft, child: hero),
        ),
      ),
    );
    navigator.currentState!.push<void>(
      MPageRoute(
        fullscreenDialog: true,
        builder: (_) => const Column(children: [Text('Details'), hero]),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final flight = tester.element(find.text('Caption'));
    expect(ModalRoute.of(flight), isNull);
    expect(
      DefaultTextStyle.of(flight).style,
      flight.theme.typography.bodyMedium.onSurface,
    );
    await tester.pumpAndSettle();
    final page = tester.element(find.text('Details'));
    expect(
      DefaultTextStyle.of(page).style,
      page.theme.typography.bodyMedium.onSurface,
    );
  });
}
