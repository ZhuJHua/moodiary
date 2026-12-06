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
      (MCalloutLevel.info, LucideIcons.info, _theme.colors.info.onSubtle),
      (
        MCalloutLevel.success,
        LucideIcons.circleCheck,
        _theme.colors.success.onSubtle,
      ),
      (
        MCalloutLevel.warning,
        LucideIcons.triangleAlert,
        _theme.colors.warning.onSubtle,
      ),
      (
        MCalloutLevel.error,
        LucideIcons.circleAlert,
        _theme.colors.danger.onSubtle,
      ),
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
    final icon = tester.widget<Icon>(find.byIcon(LucideIcons.bellOff));
    final action = find.text('Enable');
    final label = tester.widget<RichText>(
      find.descendant(of: action, matching: find.byType(RichText)),
    );
    expect(icon.color, _theme.colors.danger.onSubtle);
    expect(label.text.style?.color, _theme.colors.danger.onSubtle);
    await tester.tap(action);
    await tester.tap(find.byTooltip('Close'));
    expect((actions, dismissals), (1, 1));
  });
}
