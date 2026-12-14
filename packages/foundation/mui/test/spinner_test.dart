import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _host(Widget spinner, {bool reduced = false, bool enabled = true}) =>
    MuiTestApp(
      disableAnimations: reduced,
      home: TickerMode(
        enabled: enabled,
        child: Center(child: spinner),
      ),
    );

void main() {
  group('MSpinner', () {
    testWidgets(
      'pauses on reduced motion or TickerMode, transitions to done, and disposes cleanly',
      (tester) async {
        await tester.pumpWidget(_host(const MSpinner()));
        expect(find.bySemanticsLabel('Loading'), findsOneWidget);
        expect(tester.binding.transientCallbackCount, greaterThan(0));

        await tester.pumpWidget(_host(const MSpinner(), reduced: true));
        expect(tester.binding.transientCallbackCount, 0);

        await tester.pumpWidget(_host(const MSpinner()));
        expect(tester.binding.transientCallbackCount, greaterThan(0));

        await tester.pumpWidget(_host(const MSpinner(), enabled: false));
        expect(tester.binding.transientCallbackCount, 0);

        await tester.pumpWidget(_host(const MSpinner()));
        expect(tester.binding.transientCallbackCount, greaterThan(0));

        await tester.pumpWidget(_host(const MSpinner(done: true)));
        expect(find.bySemanticsLabel('Completed'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 650));
        expect(tester.binding.transientCallbackCount, 0);

        await tester.pumpWidget(
          _host(const MSpinner(semanticLabel: 'Syncing')),
        );
        expect(find.bySemanticsLabel('Syncing'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.binding.transientCallbackCount, 0);
      },
    );

    testWidgets('MSpinner.page reveals label and honors reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const MSpinner.page(label: 'Syncing')));
      await tester.pump(const Duration(milliseconds: 160));
      expect(find.text('Syncing'), findsOneWidget);
      expect(find.bySemanticsLabel('Syncing'), findsOneWidget);

      await tester.pumpWidget(_host(const MSpinner.page(), reduced: true));
      expect(tester.binding.transientCallbackCount, 0);
    });
  });
}
