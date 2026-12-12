import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  for (final platform in TargetPlatform.values) {
    testWidgets('$platform scroll decorations and input devices', (
      tester,
    ) async {
      final vertical = ScrollController();
      addTearDown(vertical.dispose);
      await tester.pumpWidget(
        MuiTestApp(
          platform: platform,
          density: const MuiDensity.pointer(),
          home: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: vertical,
                  children: const [SizedBox(height: 1400)],
                ),
              ),
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: const [SizedBox(width: 1400)],
                ),
              ),
            ],
          ),
        ),
      );
      final context = tester.element(find.byType(ListView).first);
      final behavior = ScrollConfiguration.of(context);
      expect(
        behavior.dragDevices,
        containsAll([
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.trackpad,
        ]),
      );
      expect(behavior.dragDevices, isNot(contains(PointerDeviceKind.mouse)));
      expect(
        find.byType(StretchingOverscrollIndicator),
        platform == TargetPlatform.android ? findsNWidgets(2) : findsNothing,
      );
      if ([
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      ].contains(platform)) {
        final bar = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
        expect(bar.controller, same(vertical));
        expect(bar.thickness, context.theme.density.scrollbarThickness);
        expect(bar.minThumbLength, 18);
        expect(bar.mainAxisMargin, 4);
        expect(
          bar.thumbColor,
          context.theme.colors.textMuted.withValues(alpha: 0.4),
        );
      } else {
        expect(find.byType(RawScrollbar), findsNothing);
      }
    });
  }

  testWidgets('Tab and arrows traverse focus, PageDown and PageUp scroll', (
    tester,
  ) async {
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
  });

  testWidgets('root overlay dismisses the alert on Escape', (tester) async {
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

  testWidgets('mouse drag selects field text inside a scroll view', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'abcdefghijklm');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MuiTestApp(
        home: ListView(
          children: [
            MField(controller: controller),
            const SizedBox(height: 1600),
          ],
        ),
      ),
    );
    final editable = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    Offset caret(int offset) => editable.localToGlobal(
      editable.getLocalRectForCaret(TextPosition(offset: offset)).centerLeft,
    );
    final mouse = await tester.startGesture(
      caret(1),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveTo(caret(5));
    await mouse.moveTo(caret(10));
    await mouse.up();
    await tester.pump();
    expect(controller.selection.textInside(controller.text), 'bcdefghij');
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  for (final brightness in Brightness.values) {
    testWidgets('$brightness system bars and task color', (tester) async {
      final theme = buildMuiTheme(brightness: brightness);
      await tester.pumpWidget(
        MuiTestApp(
          theme: theme,
          home: const MScaffold(body: SizedBox()),
        ),
      );
      expect(SystemChrome.latestStyle, systemOverlayStyleOf(brightness));
      expect(
        tester.widget<Title>(find.byType(Title)).color,
        brightness == Brightness.dark
            ? theme.colors.background
            : theme.colors.accent,
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }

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
    expect(ModalRoute.of(flight), isNull);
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

  testWidgets('desktop global scrollbar does not crush short scrollables', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MuiTestApp(
        platform: TargetPlatform.macOS,
        density: const MuiDensity.pointer(),
        home: Center(
          child: SizedBox(
            width: 200,
            height: 60,
            child: ListView(
              controller: controller,
              children: const [SizedBox(height: 300)],
            ),
          ),
        ),
      ),
    );
    controller.jumpTo(40);
    await tester.pump();
    expect(tester.takeException(), isNull);
    final bar = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
    expect(bar.mainAxisMargin, lessThanOrEqualTo(8));
    expect(bar.minThumbLength, lessThanOrEqualTo(24));
  });

  testWidgets('MuiApp exposes localizationsDelegates and restorationScopeId', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiApp(
        theme: buildMuiTheme(brightness: Brightness.light),
        restorationScopeId: 'app_root',
        localizationsDelegates: const [_TestLocalizationsDelegate()],
        home: Builder(
          builder: (context) => Text(
            '${Localizations.of<_TestLocalizations>(context, _TestLocalizations)?.greeting}:'
            '${context.muiL10n.ok}',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('hello:OK'), findsOneWidget);
    expect(
      tester.widget<WidgetsApp>(find.byType(WidgetsApp)).restorationScopeId,
      'app_root',
    );
  });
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
