import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  final trigger = find.byType(MWindowBarStatusButton);
  final ink = find.descendant(of: trigger, matching: find.byType(MInkWell));
  Future<void> mount(WidgetTester tester, Widget child) => tester.pumpWidget(
    MuiTestApp(
      density: const MuiDensity.pointer(),
      home: Align(alignment: .topCenter, child: child),
    ),
  );

  testWidgets('tones tint the icon and label without filling the trigger', (
    tester,
  ) async {
    for (final tone in MWindowBarStatusTone.values) {
      await mount(
        tester,
        MWindowBarStatusButton(
          label: 'Job',
          icon: LucideIcons.cloud,
          tone: tone,
          onPressed: () {},
        ),
      );
      final colors = tester.element(trigger).theme.colors;
      final (icon, label) = switch (tone) {
        .neutral => (colors.textMuted, colors.textMuted),
        .success => (colors.success.text, colors.text),
        .warning => (colors.warning.text, colors.warning.text),
        .danger => (colors.danger.text, colors.danger.text),
        .busy => (colors.text, colors.text),
      };
      expect(tester.getSize(trigger).height, 28);
      final control = tester.widget<MInkWell>(ink);
      expect(control.backgroundColor, MColors.transparent);
      expect(control.hoverColor, colors.fill);
      expect(control.pressedColor, colors.fillHover);
      expect(tester.widget<Text>(find.text('Job')).style!.color, label);
      if (tone == .busy) {
        expect(tester.widget<MSpinner>(find.byType(MSpinner)).color, icon);
        expect(find.byIcon(LucideIcons.cloud), findsNothing);
      } else {
        expect(tester.widget<Icon>(find.byIcon(LucideIcons.cloud)).color, icon);
      }
    }
  });

  testWidgets(
    'popover aligns to the end and holds the pressed fill until dismissed',
    (tester) async {
      await mount(
        tester,
        MWindowBarStatusButton(
          label: 'Job',
          semanticLabel: 'Job status',
          icon: LucideIcons.cloud,
          popoverBuilder: (_) => const Text('Details'),
        ),
      );
      final colors = tester.element(trigger).theme.colors;
      expect(
        find.semantics.byLabel('Job status').evaluate().single,
        isSemantics(
          isButton: true,
          hasTapAction: true,
          hasExpandedState: true,
          isExpanded: false,
        ),
      );
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(MPopover));
      expect(rect.width, 296);
      expect(rect.right, tester.getRect(trigger).right);
      expect(rect.top, greaterThan(tester.getRect(trigger).bottom));
      expect(
        tester.getTopLeft(find.text('Details')),
        rect.topLeft + const Offset(12, 12),
      );
      expect(tester.widget<MInkWell>(ink).backgroundColor, colors.fillHover);
      await tester.tapAt(const Offset(20, 400));
      await tester.pumpAndSettle();
      expect(find.byType(MPopover), findsNothing);
      expect(tester.widget<MInkWell>(ink).backgroundColor, MColors.transparent);
    },
  );

  testWidgets('direct actions skip the panel', (tester) async {
    var calls = 0;
    await mount(
      tester,
      MWindowBarStatusButton(
        label: 'Configure',
        icon: LucideIcons.cloud,
        onPressed: () => calls++,
      ),
    );
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.byType(MPopover), findsNothing);
  });
}
