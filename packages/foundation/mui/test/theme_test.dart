import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('root delegates follow the locale', (tester) async {
    const probe = Text('probe');
    Future<String> copyLabel(String language) async {
      await tester.pumpWidget(
        MuiTestApp(locale: Locale(language), home: probe),
      );
      await tester.pumpAndSettle();
      return WidgetsLocalizations.of(tester.element(find.byWidget(probe)))
          .copyButtonLabel;
    }

    expect(await copyLabel('en'), equalsIgnoringCase('Copy'));
    expect(await copyLabel('zh'), '复制');
    expect(DateFormat.MMMM('zh').format(DateTime(2026, 5)), '五月');
  });

  testWidgets('a subtree without a theme gets the default light palette', (
    tester,
  ) async {
    const probe = SizedBox();
    await tester.pumpWidget(probe);
    final theme = tester.element(find.byWidget(probe)).theme;
    expect(theme.brightness, Brightness.light);
    expect(theme.colors, buildMuiTheme(brightness: .light).colors);
  });

  testWidgets(
    'a local theme, captured or not, sets icon and selection colors',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      const probe = SizedBox(key: ValueKey('local'));
      final dark = buildMuiTheme(
        brightness: .dark,
        accent: const MuiAccent.seeded(Color(0xFF176865)),
      );
      await tester.pumpWidget(
        MuiTestApp(
          navigatorKey: navigator,
          home: MuiTheme(data: dark, child: probe),
        ),
      );
      final themes = InheritedTheme.capture(
        from: tester.element(find.byWidget(probe)),
        to: navigator.currentContext,
      );
      const overlayProbe = SizedBox(key: ValueKey('overlay'));
      final overlay = OverlayEntry(builder: (_) => themes.wrap(overlayProbe));
      navigator.currentState!.overlay!.insert(overlay);
      await tester.pumpAndSettle();
      for (final widget in [probe, overlayProbe]) {
        final context = tester.element(find.byWidget(widget));
        expect(context.theme, dark);
        expect(IconTheme.of(context).color, dark.colors.onSurface);
        final selection = DefaultSelectionStyle.of(context);
        expect(selection.cursorColor, dark.colors.primary);
        expect(
          selection.selectionColor,
          dark.colors.primary.withValues(alpha: .25),
        );
      }
      overlay.remove();
      overlay.dispose();
    },
  );
}
