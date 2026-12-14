import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'scroll behavior excludes mouse drag and adapts decorations per platform',
    (tester) async {
      for (final platform in const [
        TargetPlatform.android,
        TargetPlatform.macOS,
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        final vertical = ScrollController();
        addTearDown(vertical.dispose);
        await tester.pumpWidget(
          MuiTestApp(
            platform: platform,
            density: const MuiDensity.pointer(),
            home: ListView(
              controller: vertical,
              children: const [SizedBox(height: 1400)],
            ),
          ),
        );
        final behavior = ScrollConfiguration.of(
          tester.element(find.byType(ListView)),
        );
        expect(
          behavior.dragDevices,
          containsAll([PointerDeviceKind.touch, PointerDeviceKind.trackpad]),
        );
        expect(behavior.dragDevices, isNot(contains(PointerDeviceKind.mouse)));
        expect(
          find.byType(StretchingOverscrollIndicator),
          platform == TargetPlatform.android ? findsOneWidget : findsNothing,
        );
        expect(
          find.byType(RawScrollbar),
          platform == TargetPlatform.macOS ? findsOneWidget : findsNothing,
        );
      }
    },
  );

  testWidgets(
    'Tab and arrows traverse focus while PageDown and PageUp scroll',
    (tester) async {
      final first = FocusNode();
      final second = FocusNode();
      final scroll = ScrollController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MuiTestApp(
          home: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                Focus(
                  focusNode: first,
                  autofocus: true,
                  child: const Text('First'),
                ),
                Focus(focusNode: second, child: const Text('Second')),
                const SizedBox(height: 2200),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(second.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(first.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(300));
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
    },
  );

  testWidgets('root overlay mounts MPageRoute and dismisses alerts on Escape', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MuiTestApp(navigatorKey: navigator, home: const Text('home')),
    );
    final context = tester.element(find.text('home'));
    expect(ModalRoute.of(context), isA<MPageRoute<dynamic>>());
    expect(
      Overlay.of(context, rootOverlay: true),
      same(navigator.currentState!.overlay),
    );

    final closed = MAlert.notice(context, title: 'alert');
    await tester.pumpAndSettle();
    expect(find.text('alert'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('alert'), findsNothing);
    await closed;
  });

  testWidgets('full-screen route and flying Hero inherit readable body text', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    const hero = Hero(tag: 'caption', child: Text('Caption'));
    await tester.pumpWidget(
      MuiTestApp(
        navigatorKey: navigator,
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
    expect(
      DefaultTextStyle.of(flight).style,
      flight.theme.typography.bodyMedium.text,
    );
    await tester.pumpAndSettle();
    final page = tester.element(find.text('Details'));
    expect(
      DefaultTextStyle.of(page).style,
      page.theme.typography.bodyMedium.text,
    );
  });

  testWidgets(
    'configures Android system bars, task color, localization delegates, and restoration',
    (tester) async {
      for (final brightness in Brightness.values) {
        final theme = buildMuiTheme(brightness: brightness);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          MuiApp(
            theme: theme,
            restorationScopeId: 'app_root',
            localizationsDelegates: const [_TestLocalizationsDelegate()],
            home: Builder(
              builder: (context) => MScaffold(
                body: Text(
                  '${Localizations.of<_TestLocalizations>(context, _TestLocalizations)?.greeting}:'
                  '${context.muiL10n.ok}',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(SystemChrome.latestStyle, systemOverlayStyleOf(brightness));
        expect(
          tester.widget<Title>(find.byType(Title)).color,
          brightness == Brightness.dark
              ? theme.colors.background
              : theme.colors.accent,
        );
        expect(find.text('hello:OK'), findsOneWidget);
        expect(
          tester.widget<WidgetsApp>(find.byType(WidgetsApp)).restorationScopeId,
          'app_root',
        );
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}

class _TestLocalizations {
  const _TestLocalizations(this.greeting);
  final String greeting;
}

class _TestLocalizationsDelegate
    extends LocalizationsDelegate<_TestLocalizations> {
  const _TestLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<_TestLocalizations> load(Locale locale) async =>
      const _TestLocalizations('hello');

  @override
  bool shouldReload(_TestLocalizationsDelegate old) => false;
}
