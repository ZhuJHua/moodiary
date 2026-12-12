import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as liquid;
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  const destinations = [
    MGlassNavDestination(icon: Icon(LucideIcons.house), label: 'Home'),
    MGlassNavDestination(icon: Icon(LucideIcons.user), label: 'Me'),
  ];

  testWidgets(
    'Android glass bar tints action icon with accentText on light presets',
    (tester) async {
      for (final accent in [
        MuiAccent.yellow,
        MuiAccent.lime,
        MuiAccent.mint,
        MuiAccent.sky,
        MuiAccent.amber,
      ]) {
        final theme = buildMuiTheme(
          brightness: Brightness.light,
          accent: accent,
        );
        await tester.pumpWidget(
          MuiTestApp(
            theme: theme,
            home: Align(
              alignment: Alignment.bottomCenter,
              child: MGlassNavBar(
                destinations: destinations,
                selectedIndex: 0,
                onDestinationSelected: (_) {},
                action: MNavAction(
                  icon: const Icon(LucideIcons.plus),
                  tooltip: 'Write',
                  onPressed: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final action = find.byIcon(LucideIcons.plus);
        expect(
          IconTheme.of(tester.element(action)).color,
          theme.colors.accentText,
          reason:
              '$accent should use accentText rather than light step-9 primary',
        );
        expect(
          IconTheme.of(tester.element(find.byIcon(LucideIcons.house))).color,
          theme.colors.accentText,
        );
        expect(
          tester.widget<Text>(find.text('Home')).style?.color,
          theme.colors.accentText,
        );
        expect(
          IconTheme.of(tester.element(find.byIcon(LucideIcons.user))).color,
          theme.colors.textMuted,
        );
        expect(
          tester.widget<Text>(find.text('Me')).style?.color,
          theme.colors.textMuted,
        );
        expect(theme.colors.accentText, isNot(theme.colors.accent));
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'iOS glass bar uses accentText and clamps text scaling instead of disabling it',
    (tester) async {
      final theme = buildMuiTheme(
        brightness: Brightness.light,
        accent: MuiAccent.yellow,
      );
      await tester.pumpWidget(
        MuiTestApp(
          theme: theme,
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Align(
            alignment: Alignment.bottomCenter,
            child: MGlassNavBar(
              destinations: destinations,
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              action: MNavAction(
                icon: const Icon(LucideIcons.plus),
                tooltip: 'Write',
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      final tabBar = tester.widget<liquid.GlassTabBar>(
        find.byType(liquid.GlassTabBar),
      );
      expect(tabBar.selectedIconColor, theme.colors.accentText);
      expect(tabBar.selectedLabelColor, theme.colors.accentText);
      expect(tabBar.unselectedIconColor, theme.colors.textMuted);
      expect(tabBar.unselectedLabelColor, theme.colors.textMuted);
      expect(tabBar.extraButton!.iconColor, theme.colors.accentText);
      final scaler = MediaQuery.textScalerOf(
        tester.element(find.byType(liquid.GlassTabBar)),
      );
      expect(scaler.scale(10), closeTo(12, 0.01));
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'Android glass bar tabs and action button are keyboard focusable and clamp text scaling',
    (tester) async {
      var selected = 0;
      var actionTaps = 0;
      await tester.pumpWidget(
        MuiTestApp(
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Align(
            alignment: Alignment.bottomCenter,
            child: StatefulBuilder(
              builder: (_, setState) => MGlassNavBar(
                destinations: destinations,
                selectedIndex: selected,
                onDestinationSelected: (index) =>
                    setState(() => selected = index),
                action: MNavAction(
                  icon: const Icon(LucideIcons.plus),
                  tooltip: 'Write',
                  onPressed: () => actionTaps++,
                ),
              ),
            ),
          ),
        ),
      );

      final scaler = MediaQuery.textScalerOf(tester.element(find.text('Home')));
      expect(scaler.scale(10), closeTo(12, 0.01));

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        Focus.of(tester.element(find.text('Home'))).hasPrimaryFocus,
        isTrue,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(Focus.of(tester.element(find.text('Me'))).hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(selected, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        Focus.of(tester.element(find.byIcon(LucideIcons.plus))).hasPrimaryFocus,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(actionTaps, 1);

      final semantics = tester.ensureSemantics();
      expect(
        find.semantics.byAction(SemanticsAction.tap),
        findsExactly(3),
        reason: '2 tabs + 1 merged action button (no duplicate tap node)',
      );
      final actionNode = find.semantics.byLabel('Write');
      expect(actionNode, findsOne);
      expect(
        actionNode.evaluate().single,
        matchesSemantics(
          label: 'Write',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          isFocused: true,
          hasFocusAction: true,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(actionNode);
      await tester.pumpAndSettle();
      expect(actionTaps, 2);
      semantics.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
