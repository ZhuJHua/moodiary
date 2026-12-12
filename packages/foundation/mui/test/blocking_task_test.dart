import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  late BuildContext page;
  late int taps;

  for (final observe in [false, true]) {
    testWidgets('each task restores its own theme (observer=$observe)', (
      tester,
    ) async {
      final dark = buildMuiTheme(brightness: .dark);
      await tester.pumpWidget(
        MuiTestApp(
          navigatorObservers: [if (observe) MBlockingTaskObserver()],
          home: Column(
            children: [
              const Text('light'),
              MuiTheme(data: dark, child: const Text('dark')),
            ],
          ),
        ),
      );
      final first = MBlockingTask.run(
        tester.element(find.text('dark')),
        label: 'first',
      );
      await tester.pump();
      expect(
        tester.widget<Text>(find.text('first')).style!.color,
        dark.colors.onInverse,
      );
      final light = tester.element(find.text('light'));
      final second = MBlockingTask.run(light, label: 'second');
      await tester.pump();
      expect(
        tester.widget<Text>(find.text('second')).style!.color,
        light.theme.colors.onInverse,
      );
      final done = second.done();
      await tester.pump();
      await done;
      expect(
        tester.widget<Text>(find.text('first')).style!.color,
        dark.colors.onInverse,
      );
      final cleanup = first.done();
      await tester.pumpAndSettle();
      await cleanup;
    });

    testWidgets(
      'blocking suspends and restores keyboard focus (observer=$observe)',
      (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        var count = 0;
        await tester.pumpWidget(
          MuiTestApp(
            navigatorObservers: [if (observe) MBlockingTaskObserver()],
            home: MScaffold(
              body: MInkWell(
                focusNode: node,
                onTap: () => count++,
                child: const Text('Run'),
              ),
            ),
          ),
        );
        node.requestFocus();
        await tester.pump();
        expect(node.hasPrimaryFocus, isTrue);
        final context = tester.element(find.text('Run'));
        final first = MBlockingTask.run(context);
        final second = MBlockingTask.run(context);
        await tester.pump();
        first.done();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(count, 0);
        final done = second.done();
        await tester.pumpAndSettle();
        await done;
        expect(node.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(count, 1);
      },
    );
  }

  Future<void> pumpWindow(WidgetTester tester, {bool observe = false}) {
    taps = 0;
    return tester.pumpWidget(
      MuiTestApp(
        navigatorObservers: [
          if (observe)
            MBlockingTaskObserver(
              coversTasks: (route) => route.settings.name == '/lock',
            ),
        ],
        home: Builder(
          builder: (context) {
            page = context;
            return GestureDetector(
              behavior: .opaque,
              onTap: () => taps++,
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
  }

  testWidgets('blocks back and barrier taps until done completes', (
    tester,
  ) async {
    await pumpWindow(tester);
    final MBlockingTaskHandle task = MBlockingTask.run(page, label: 'Saving');
    await tester.pump();
    await tester.tapAt(const Offset(8, 8));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(taps, 0);
    expect(find.text('Saving'), findsOneWidget);
    final route = ModalRoute.of(tester.element(find.text('Saving')));
    expect(route, isA<PopupRoute<void>>());
    expect(route!.barrierDismissible, isFalse);

    final done = task.done();
    final again = task.done();
    await tester.pumpAndSettle();
    await Future.wait([done, again]);
    await task.done();
    expect(find.text('Saving'), findsNothing);
    await tester.tapAt(const Offset(8, 8));
    expect(taps, 1);
  });

  testWidgets('nested and root callers share a popup covering the window', (
    tester,
  ) async {
    late BuildContext nestedPage;
    var outerTaps = 0;
    await tester.pumpWidget(
      MuiTestApp(
        home: MScaffold(
          body: Column(
            children: [
              MButton(
                variant: .plain,
                onPressed: () => outerTaps++,
                label: 'Outside',
              ),
              Expanded(
                child: Navigator(
                  onGenerateRoute: (_) => MPageRoute<void>(
                    builder: (context) {
                      nestedPage = context;
                      return const SizedBox.expand();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final outside = find.text('Outside');
    final outerPage = tester.element(outside);
    final outsidePosition = tester.getCenter(outside);
    final nested = MBlockingTask.run(nestedPage, label: 'Nested');
    await tester.pump();
    final popup = ModalRoute.of(tester.element(find.text('Nested')))!;
    expect(popup.navigator, same(Navigator.of(outerPage)));
    await tester.tapAt(outsidePosition);
    expect(outerTaps, 0);

    final outer = MBlockingTask.run(outerPage, label: 'Outer');
    await tester.pump();
    expect(ModalRoute.of(tester.element(find.text('Outer'))), same(popup));
    final outerDone = outer.done();
    await tester.pump();
    await outerDone;
    expect(find.text('Nested'), findsOneWidget);
    final nestedDone = nested.done();
    await tester.pumpAndSettle();
    await nestedDone;
    await tester.tapAt(outsidePosition);
    expect(outerTaps, 1);
  });

  for (final oldestFirst in [true, false]) {
    testWidgets(
      'concurrent tasks close independently, oldestFirst=$oldestFirst',
      (tester) async {
        await pumpWindow(tester);
        final first = MBlockingTask.run(page, label: 'First');
        await tester.pump();
        final popup = ModalRoute.of(tester.element(find.text('First')));
        final second = MBlockingTask.run(page, label: 'Second');
        await tester.pump();
        expect(find.text('Second'), findsOneWidget);
        expect(find.text('First'), findsNothing);
        expect(find.byType(MSpinner), findsOneWidget);
        expect(ModalRoute.of(tester.element(find.text('Second'))), same(popup));

        final done = (oldestFirst ? first : second).done();
        await tester.pump();
        await done;
        expect(find.text(oldestFirst ? 'Second' : 'First'), findsOneWidget);
        final remaining = (oldestFirst ? second : first).done();
        await tester.pumpAndSettle();
        await remaining;
        expect(Navigator.of(page).canPop(), isFalse);
      },
    );
  }

  testWidgets('the handle survives removal of its calling page', (
    tester,
  ) async {
    await pumpWindow(tester);
    final navigator = Navigator.of(page);
    late BuildContext caller;
    final route = MPageRoute<void>(
      builder: (context) {
        caller = context;
        return const MScaffold(body: SizedBox.expand());
      },
    );
    navigator.push(route);
    await tester.pumpAndSettle();
    final task = MBlockingTask.run(caller, label: 'Saving');
    navigator.removeRoute(route);
    await tester.pump();
    expect(caller.mounted, isFalse);
    expect(find.text('Saving'), findsOneWidget);
    final done = task.done();
    await tester.pumpAndSettle();
    await done;
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('a pushed page stays blocked until the task finishes', (
    tester,
  ) async {
    await pumpWindow(tester, observe: true);
    final navigator = Navigator.of(page);
    final task = MBlockingTask.run(page, label: 'Exporting');
    navigator.push<void>(
      MPageRoute(
        builder: (_) => MScaffold(
          body: GestureDetector(
            behavior: .opaque,
            onTap: () => taps++,
            child: const SizedBox.expand(child: Text('Next')),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tapAt(const Offset(8, 8));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Exporting'), findsOneWidget);
    expect(taps, 0);
    final done = task.done();
    await tester.pumpAndSettle();
    await done;
    await tester.tapAt(const Offset(8, 8));
    expect(taps, 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Next'), findsNothing);
  });

  testWidgets('finishing beneath the lock page leaves that page active', (
    tester,
  ) async {
    await pumpWindow(tester, observe: true);
    final navigator = Navigator.of(page);
    final task = MBlockingTask.run(page, label: 'Exporting');
    await tester.pump();
    navigator.push<void>(
      MPageRoute(
        settings: const RouteSettings(name: '/lock'),
        builder: (_) => const MScaffold(body: Text('Locked')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Exporting'), findsNothing);
    final done = task.done();
    await tester.pumpAndSettle();
    await done;
    expect(find.text('Locked'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(navigator.canPop(), isFalse);
    expect(find.text('Exporting'), findsNothing);
  });

  testWidgets('without an observer done removes only the covered popup', (
    tester,
  ) async {
    await pumpWindow(tester);
    final navigator = Navigator.of(page);
    final task = MBlockingTask.run(page);
    await tester.pump();
    expect(find.byType(MSpinner), findsOneWidget);
    expect(find.byType(Text), findsNothing);
    final popup = ModalRoute.of(tester.element(find.byType(MSpinner)))!;
    final next = MPageRoute<void>(
      builder: (_) => const MScaffold(body: Text('Next')),
    );
    navigator.push(next);
    await tester.pumpAndSettle();
    expect(next.isCurrent, isTrue);
    final done = task.done();
    await tester.pumpAndSettle();
    await done;
    await task.done();
    expect(popup.isActive, isFalse);
    expect(next.isCurrent, isTrue);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('a closed window handle leaves a new window task active', (
    tester,
  ) async {
    await pumpWindow(tester);
    final old = MBlockingTask.run(page, label: 'Old');
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpWindow(tester);
    final current = MBlockingTask.run(page, label: 'Current');
    await old.done();
    await tester.pump();
    expect(find.text('Current'), findsOneWidget);
    final done = current.done();
    await tester.pumpAndSettle();
    await done;
  });

  testWidgets(
    'observer re-raises active blocking barrier above a later-pushed route and earlier overlay entries',
    (tester) async {
      await pumpWindow(tester, observe: true);
      final navigator = Navigator.of(page);
      final task = MBlockingTask.run(page, label: 'Syncing');
      await tester.pump();

      // Insert an overlay entry above the blocking task, then push a new non-covering route.
      var strayTaps = 0;
      final stray = OverlayEntry(
        builder: (_) => Positioned(
          top: 0,
          left: 0,
          width: 80,
          height: 80,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => strayTaps++,
          ),
        ),
      );
      navigator.overlay!.insert(stray);
      addTearDown(() {
        stray
          ..remove()
          ..dispose();
      });
      await tester.pump();

      var routeTaps = 0;
      navigator.push<void>(
        MPageRoute(
          builder: (_) => MScaffold(
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => routeTaps++,
              child: const SizedBox.expand(child: Text('Pushed')),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Blocking barrier was re-inserted on top of both the pushed route and the stray overlay entry.
      await tester.tapAt(const Offset(20, 20));
      await tester.tapAt(const Offset(200, 200));
      await tester.pump();
      expect(strayTaps, 0);
      expect(routeTaps, 0);
      expect(find.text('Syncing'), findsOneWidget);

      final done = task.done();
      await tester.pumpAndSettle();
      await done;

      await tester.tapAt(const Offset(200, 200));
      expect(routeTaps, 1);
    },
  );
}
