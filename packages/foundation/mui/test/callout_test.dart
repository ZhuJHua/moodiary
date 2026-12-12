import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

final _theme = buildMuiTheme(brightness: .light, accent: MuiAccent.indigo);

Future<void> _pump(WidgetTester tester, MCallout callout) => tester.pumpWidget(
  MuiTestApp(
    theme: _theme,
    home: MScaffold(body: callout),
  ),
);

void main() {
  testWidgets('each level picks its icon and accent', (tester) async {
    for (final (level, icon, status) in [
      (MCalloutLevel.info, LucideIcons.info, _theme.colors.info),
      (MCalloutLevel.success, LucideIcons.circleCheck, _theme.colors.success),
      (MCalloutLevel.warning, LucideIcons.triangleAlert, _theme.colors.warning),
      (MCalloutLevel.error, LucideIcons.circleAlert, _theme.colors.danger),
    ]) {
      await _pump(
        tester,
        MCallout(level: level, title: 'Title', message: 'Body'),
      );
      expect(tester.widget<Icon>(find.byIcon(icon)).color, status.onSubtle);
      for (final label in ['Title', 'Body']) {
        expect(
          tester.widget<Text>(find.text(label)).style?.color,
          status.onSubtle,
        );
      }
      final panel = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(MCallout),
          matching: find.byType(DecoratedBox),
        ),
      );
      final decoration = panel.decoration as ShapeDecoration;
      expect(decoration.color, status.subtle);
      expect(
        decoration.shape,
        RoundedSuperellipseBorder(
          borderRadius: _theme.containerBorderRadius(.group),
        ),
      );
    }
    expect(
      find.semantics.byPredicate((node) => node.flagsCollection.isButton),
      findsNothing,
    );
  });

  testWidgets('notice uses the accent soft surface and foreground', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        theme: _theme,
        home: const MNoticeItem(
          icon: LucideIcons.info,
          title: 'Title',
          body: 'Details',
        ),
      ),
    );
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(MNoticeItem),
        matching: find.byType(DecoratedBox),
      ),
    );
    final decoration = box.decoration as ShapeDecoration;
    expect(decoration.color, _theme.colors.accentSoft);
    expect(
      decoration.shape,
      RoundedSuperellipseBorder(
        borderRadius: _theme.containerBorderRadius(.group),
      ),
    );
    expect(
      tester.widget<Icon>(find.byIcon(LucideIcons.info)).color,
      _theme.colors.onAccentSoft,
    );
    for (final label in ['Title', 'Details']) {
      expect(
        tester.widget<Text>(find.text(label)).style?.color,
        _theme.colors.onAccentSoft,
      );
    }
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
