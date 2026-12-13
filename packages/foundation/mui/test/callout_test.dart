import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<void> _pump(WidgetTester tester, MCallout callout) =>
    tester.pumpWidget(MuiTestApp(home: MScaffold(body: callout)));

void main() {
  group('MCallout', () {
    testWidgets('renders title, message, and level icon without button role', (
      tester,
    ) async {
      await _pump(
        tester,
        const MCallout(
          level: MCalloutLevel.warning,
          title: 'Storage low',
          message: 'Free up space to continue syncing.',
        ),
      );

      expect(find.text('Storage low'), findsOneWidget);
      expect(find.text('Free up space to continue syncing.'), findsOneWidget);
      expect(find.byIcon(LucideIcons.triangleAlert), findsOneWidget);
      expect(
        find.semantics.byPredicate((node) => node.flagsCollection.isButton),
        findsNothing,
      );
    });

    testWidgets('invokes action and dismiss callbacks', (tester) async {
      var actions = 0;
      var dismissals = 0;
      await _pump(
        tester,
        MCallout(
          level: .error,
          icon: LucideIcons.bellOff,
          title: 'Notifications off',
          message: 'Enable notifications to receive reminders.',
          actionLabel: 'Enable',
          onAction: () => actions++,
          onDismiss: () => dismissals++,
        ),
      );

      expect(find.byIcon(LucideIcons.bellOff), findsOneWidget);
      await tester.tap(find.text('Enable'));
      await tester.tap(find.byTooltip('Close'));
      expect((actions, dismissals), (1, 1));
    });
  });
}
