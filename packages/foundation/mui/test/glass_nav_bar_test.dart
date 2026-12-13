import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as liquid;
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _destinations = [
  MGlassNavDestination(icon: Icon(LucideIcons.house), label: 'Home'),
  MGlassNavDestination(icon: Icon(LucideIcons.user), label: 'Me'),
];

Future<void> _pumpBar(
  WidgetTester tester, {
  ValueChanged<int>? onSelected,
  VoidCallback? onAction,
  double textScale = 1.0,
}) async {
  var selected = 0;
  await tester.pumpWidget(
    MuiTestApp(
      builder: (_, child) => MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Align(
        alignment: Alignment.bottomCenter,
        child: StatefulBuilder(
          builder: (_, setState) => MGlassNavBar(
            destinations: _destinations,
            selectedIndex: selected,
            onDestinationSelected: (i) {
              setState(() => selected = i);
              onSelected?.call(i);
            },
            action: MNavAction(
              icon: const Icon(LucideIcons.plus),
              tooltip: 'Write',
              onPressed: onAction ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('MGlassNavBar', () {
    testWidgets('tapping destinations and action updates selected state', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        var selected = 0;
        var actionTaps = 0;

        await _pumpBar(
          tester,
          onSelected: (i) => selected = i,
          onAction: () => actionTaps++,
        );
        expect(
          find.semantics.byLabel('Home').evaluate().single,
          isSemantics(isButton: true, isSelected: true, hasTapAction: true),
        );
        expect(
          find.semantics.byLabel('Me').evaluate().single,
          isSemantics(
            isButton: true,
            hasSelectedState: true,
            isSelected: false,
            hasTapAction: true,
          ),
        );

        await tester.tap(find.text('Me'));
        await tester.pumpAndSettle();
        expect(selected, 1);
        expect(
          find.semantics.byLabel('Me').evaluate().single,
          isSemantics(isButton: true, isSelected: true, hasTapAction: true),
        );

        await tester.tap(find.byIcon(LucideIcons.plus));
        await tester.pumpAndSettle();
        expect(actionTaps, 1);
      } finally {
        semantics.dispose();
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
      'supports keyboard navigation, merged semantics, and clamped scaling',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          var selected = 0;
          var actionTaps = 0;

          await _pumpBar(
            tester,
            textScale: 1.5,
            onSelected: (i) => selected = i,
            onAction: () => actionTaps++,
          );
          expect(
            MediaQuery.textScalerOf(tester.element(find.text('Home')))
                .scale(10),
            closeTo(12, 0.01),
          );

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(selected, 1);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(actionTaps, 1);

          expect(find.semantics.byAction(SemanticsAction.tap), findsExactly(3));
          final actionNode = find.semantics.byLabel('Write');
          expect(actionNode, findsOne);
          tester.semantics.tap(actionNode);
          await tester.pumpAndSettle();
          expect(actionTaps, 2);
        } finally {
          semantics.dispose();
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'renders GlassTabBar with action and clamped text scale on iOS',
      (tester) async {
        await _pumpBar(tester, textScale: 1.5);
        final tabBar = tester.widget<liquid.GlassTabBar>(
          find.byType(liquid.GlassTabBar),
        );
        expect(tabBar.tabs, hasLength(2));
        expect(tabBar.extraButton?.label, 'Write');
        expect(
          MediaQuery.textScalerOf(
            tester.element(find.byType(liquid.GlassTabBar)),
          ).scale(10),
          closeTo(12, 0.01),
        );
        await tester.pumpWidget(const SizedBox());
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}
