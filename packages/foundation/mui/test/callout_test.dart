import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

final _theme = buildMuiTheme(brightness: .light);

Future<void> _pump(WidgetTester tester, MCallout callout) => tester.pumpWidget(
  MuiTestApp(
    theme: _theme,
    home: MScaffold(body: callout),
  ),
);

void main() {
  testWidgets('each level picks its icon and accent', (tester) async {
    for (final (level, icon, color) in [
      (MCalloutLevel.info, LucideIcons.info, _theme.info),
      (MCalloutLevel.success, LucideIcons.circleCheck, _theme.success),
      (MCalloutLevel.warning, LucideIcons.triangleAlert, _theme.warning),
      (MCalloutLevel.error, LucideIcons.circleAlert, _theme.colors.error),
    ]) {
      await _pump(tester, MCallout(level: level, message: 'Body'));
      expect(tester.widget<Icon>(find.byIcon(icon)).color, color);
    }
    expect(
      find.semantics.byPredicate((node) => node.flagsCollection.isButton),
      findsNothing,
    );
  });

  testWidgets('title, action and dismiss', (tester) async {
    var actions = 0;
    var dismissals = 0;
    await _pump(
      tester,
      MCallout(
        level: .error,
        icon: LucideIcons.bellOff,
        title: 'Off',
        message: 'Body',
        actionLabel: 'Enable',
        onAction: () => actions++,
        onDismiss: () => dismissals++,
      ),
    );
    expect(find.text('Off'), findsOneWidget);
    expect(find.byIcon(LucideIcons.bellOff), findsOneWidget);
    await tester.tap(find.text('Enable'));
    await tester.tap(find.byTooltip('Close'));
    expect((actions, dismissals), (1, 1));
  });
}
