import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _app(Widget home, {bool reduced = false}) =>
    MuiTestApp(disableAnimations: reduced, home: home);

const _start = MSidePanel(semanticLabel: 'Categories', child: Text('Start'));
const _end = MSidePanel(width: 240, child: Text('End'));

void main() {
  testWidgets('panel and body styles, focus, close action and barrier', (
    tester,
  ) async {
    final trigger = FocusNode();
    addTearDown(trigger.dispose);
    final key = GlobalKey<MScaffoldState>();
    await tester.pumpWidget(
      _app(
        MScaffold(
          key: key,
          appBar: const MAppBar(),
          body: Center(
            child: Builder(
              builder: (context) => MInkWell(
                focusNode: trigger,
                onTap: MScaffold.of(context).openStartPanel,
                child: const Text('Open'),
              ),
            ),
          ),
          startPanel: MSidePanel(
            semanticLabel: 'Categories',
            child: Center(
              child: Builder(
                builder: (context) => MInkWell(
                  onTap: () => MSidePanel.close(context),
                  child: const Text('Done'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    trigger.requestFocus();
    await tester.pump();
    final body = tester.element(find.text('Open'));
    expect(
      DefaultTextStyle.of(body).style,
      body.theme.typography.bodyMedium.text,
    );
    expect(IconTheme.of(body).color, body.theme.colors.text);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(key.currentState!.isStartPanelOpen, isTrue);
    expect(find.byType(MIconButton), findsNothing);
    final panel = tester.element(find.text('Done'));
    expect(FocusScope.of(panel).hasFocus, isTrue);
    expect(trigger.hasFocus, isFalse);
    expect(
      tester
          .widget<ColoredBox>(
            find
                .ancestor(
                  of: find.text('Done'),
                  matching: find.byType(ColoredBox),
                )
                .first,
          )
          .color,
      panel.theme.colors.fillSubtle,
    );
    expect(
      DefaultTextStyle.of(panel).style,
      panel.theme.typography.bodyMedium.text,
    );
    expect(IconTheme.of(panel).color, panel.theme.colors.text);
    expect(find.bySemanticsLabel('Close'), findsOneWidget);
    expect(find.bySemanticsLabel('Categories'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);
    expect(trigger.hasPrimaryFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final pushAfterClose in [false, true]) {
    testWidgets(
      pushAfterClose
          ? 'closing before a push does not refocus the covered page'
          : 'Escape closes only the panel and restores focus',
      (tester) async {
        final key = GlobalKey<MScaffoldState>();
        final trigger = FocusNode();
        addTearDown(trigger.dispose);
        await tester.pumpWidget(_app(const Text('Root')));
        final nav = Navigator.of(tester.element(find.text('Root')));
        nav.push<void>(
          MPageRoute(
            builder: (_) => MScaffold(
              key: key,
              body: Focus(focusNode: trigger, child: const Text('Detail')),
              startPanel: MSidePanel(
                child: Center(
                  child: Builder(
                    builder: (context) => MInkWell(
                      onTap: () {
                        MSidePanel.close(context);
                        nav.push<void>(
                          MPageRoute(builder: (_) => const Text('Management')),
                        );
                      },
                      child: const Text('Manage'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        trigger.requestFocus();
        await tester.pump();
        expect(trigger.hasPrimaryFocus, isTrue);
        key.currentState!.openStartPanel();
        await tester.pumpAndSettle();
        expect(trigger.hasFocus, isFalse);
        final manage = find.text('Manage');
        expect(FocusScope.of(tester.element(manage)).hasFocus, isTrue);

        if (pushAfterClose) {
          var regainedFocus = false;
          trigger.addListener(() => regainedFocus |= trigger.hasFocus);
          await tester.tap(manage);
          await tester.pumpAndSettle();
          expect(find.text('Management'), findsOneWidget);
          expect(regainedFocus, isFalse);
          nav.pop();
          await tester.pumpAndSettle();
          expect(find.text('Detail'), findsOneWidget);
          expect(trigger.hasPrimaryFocus, isTrue);
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text('Detail'), findsOneWidget);
          expect(trigger.hasPrimaryFocus, isTrue);
        }
        expect(key.currentState!.isStartPanelOpen, isFalse);
        expect(manage, findsNothing);
      },
    );
  }

  testWidgets('global key switches panels and scrim dismisses', (tester) async {
    final key = GlobalKey<MScaffoldState>();
    await tester.pumpWidget(
      _app(
        MScaffold(
          key: key,
          body: const SizedBox(),
          startPanel: _start,
          endPanel: _end,
        ),
      ),
    );
    key.currentState!.openStartPanel();
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byWidget(_start)),
      const Rect.fromLTWH(0, 0, 304, 600),
    );
    key.currentState!.openEndPanel();
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byWidget(_end)),
      const Rect.fromLTWH(560, 0, 240, 600),
    );
    expect(key.currentState!.isStartPanelOpen, isFalse);
    expect(key.currentState!.isEndPanelOpen, isTrue);
    final theme = tester.element(find.byWidget(_end)).theme;
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox &&
            widget.color ==
                theme.colors.scrim.withValues(
                  alpha: theme.states.barrierOpacity,
                ),
      ),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(100, 300));
    await tester.pumpAndSettle();
    expect(key.currentState!.isEndPanelOpen, isFalse);
    expect(find.byWidget(_end), findsNothing);
    expect(Navigator.of(key.currentContext!).canPop(), isFalse);
  });

  testWidgets(
    'panel fits narrow screens, respects safe areas and releases route history on removal',
    (tester) async {
      final key = GlobalKey<MScaffoldState>();
      const content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text('Categories')],
      );
      const panel = MSidePanel(child: content);
      Future<void> show({required bool ticking, MSidePanel? start = panel}) =>
          tester.pumpWidget(
            _app(
              Center(
                child: SizedBox(
                  width: 220,
                  child: MediaQuery(
                    data: const MediaQueryData(
                      padding: EdgeInsets.only(top: 24, bottom: 12),
                      textScaler: TextScaler.linear(2),
                    ),
                    child: TickerMode(
                      enabled: ticking,
                      child: MScaffold(
                        key: key,
                        body: const SizedBox(),
                        startPanel: start,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
      await show(ticking: false);
      key.currentState!.openStartPanel();
      await tester.pump();
      final target = find.byWidget(panel);
      final hidden = tester.getRect(target);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(target), hidden);
      await show(ticking: true);
      await tester.pumpAndSettle();
      expect(tester.getRect(target), const Rect.fromLTWH(290, 0, 220, 600));
      expect(
        tester.getRect(find.byWidget(content)),
        const Rect.fromLTWH(290, 24, 220, 564),
      );
      final theme = tester.element(target).theme;
      expect(
        find.descendant(
          of: target,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ColoredBox && widget.color == theme.colors.fillSubtle,
          ),
        ),
        findsOneWidget,
      );
      final clip = tester.widget<ClipRSuperellipse>(
        find
            .ancestor(of: target, matching: find.byType(ClipRSuperellipse))
            .first,
      );
      final corner = Radius.circular(theme.containerRadius(.group));
      expect(
        clip.borderRadius,
        BorderRadiusDirectional.horizontal(end: corner),
      );
      expect(
        MuiRadius.of(tester.element(target)),
        BorderRadius.horizontal(right: corner),
      );
      final route = ModalRoute.of(key.currentContext!)!;
      expect(route.willHandlePopInternally, isTrue);
      await show(ticking: true, start: null);
      expect(route.willHandlePopInternally, isFalse);
      expect(target, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final start in [true, false]) {
    testWidgets(
      '${start ? 'start' : 'end'} edge drag tracks position, settles by midpoint or fling',
      (tester) async {
        final key = GlobalKey<MScaffoldState>();
        await tester.pumpWidget(
          _app(
            MScaffold(
              key: key,
              body: const SizedBox(),
              startPanel: _start,
              endPanel: _end,
            ),
          ),
        );
        final direction = start ? 1.0 : -1.0;
        final edge = Offset(start ? 0 : 800, 300);
        final target = find.byWidget(start ? _start : _end);
        final inside = edge + Offset(direction * 10, 0);
        await tester.dragFrom(
          edge + Offset(direction * 21, 0),
          Offset(direction * 230, 0),
        );
        await tester.pumpAndSettle();
        expect(target, findsNothing);
        final drag = await tester.startGesture(inside);
        await drag.moveBy(Offset(direction * 90, 0));
        await tester.pump();
        final rect = tester.getRect(target);
        expect(start ? rect.right : 800 - rect.left, closeTo(90, 1));
        await drag.up();
        await tester.pumpAndSettle();
        expect(target, findsNothing);
        await tester.dragFrom(inside, Offset(direction * 210, 0));
        await tester.pumpAndSettle();
        expect(target, findsOneWidget);
        await tester.dragFrom(
          edge + Offset(direction * 230, 0),
          Offset(-direction * 195, 0),
        );
        await tester.pumpAndSettle();
        expect(target, findsNothing);
        await tester.flingFrom(inside, Offset(direction * 90, 0), 1000);
        await tester.pumpAndSettle();
        expect(target, findsOneWidget);
      },
    );
  }

  testWidgets(
    'disabled edge stays closed and motion preference applies mid-transition',
    (tester) async {
      final key = GlobalKey<MScaffoldState>();
      const panel = MSidePanel(
        enableOpenDragGesture: false,
        child: Text('Panel'),
      );
      final home = MScaffold(
        key: key,
        body: const SizedBox(),
        startPanel: panel,
      );
      final target = find.byWidget(panel);
      await tester.pumpWidget(_app(home));
      await tester.dragFrom(const Offset(5, 300), const Offset(210, 0));
      await tester.pumpAndSettle();
      expect(target, findsNothing);
      key.currentState!.openStartPanel();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.getRect(target).left, inExclusiveRange(-304, 0));
      await tester.pumpWidget(_app(home, reduced: true));
      expect(tester.getRect(target).left, 0);
      key.currentState!.closePanels();
      await tester.pump();
      expect(target, findsNothing);
      key.currentState!.openStartPanel();
      await tester.pump();
      expect(tester.getRect(target).left, 0);
    },
  );

  for (final veto in [false, true]) {
    testWidgets('system back consumes panel before page history (veto=$veto)', (
      tester,
    ) async {
      final key = GlobalKey<MScaffoldState>();
      var pageHistoryChanges = 0;
      await tester.pumpWidget(_app(const Text('Root')));
      final nav = Navigator.of(tester.element(find.text('Root')));
      nav.push<void>(
        MPageRoute(
          builder: (_) => PopScope(
            canPop: !veto,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) pageHistoryChanges++;
            },
            child: MScaffold(
              key: key,
              body: const Text('Detail'),
              endPanel: _end,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      key.currentState!.openEndPanel();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byWidget(_end), findsNothing);
      expect(find.text('Detail'), findsOneWidget);
      expect(pageHistoryChanges, 0);
      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(pageHistoryChanges, veto ? 1 : 0);
      expect(find.text('Detail'), veto ? findsOneWidget : findsNothing);
    });
  }

  for (final start in [true, false]) {
    testWidgets(
      'RTL ${start ? 'start' : 'end'} panel mirrors edge placement, radius and drag direction',
      (tester) async {
        final key = GlobalKey<MScaffoldState>();
        await tester.pumpWidget(
          MuiTestApp(
            builder: (_, child) =>
                Directionality(textDirection: TextDirection.rtl, child: child!),
            home: MScaffold(
              key: key,
              body: const SizedBox(),
              startPanel: _start,
              endPanel: _end,
            ),
          ),
        );
        // In RTL, start is on the physical right edge (drag left = -1),
        // and end is on the physical left edge (drag right = +1).
        final direction = start ? -1.0 : 1.0;
        final edge = Offset(start ? 800 : 0, 300);
        final target = find.byWidget(start ? _start : _end);
        final inside = edge + Offset(direction * 10, 0);

        await tester.dragFrom(inside, Offset(direction * 210, 0));
        await tester.pumpAndSettle();
        expect(target, findsOneWidget);
        expect(
          tester.getRect(target),
          start
              ? const Rect.fromLTWH(496, 0, 304, 600)
              : const Rect.fromLTWH(0, 0, 240, 600),
        );
        final clip = tester.widget<ClipRSuperellipse>(
          find
              .ancestor(of: target, matching: find.byType(ClipRSuperellipse))
              .first,
        );
        final corner = Radius.circular(
          tester.element(target).theme.containerRadius(.group),
        );
        expect(
          clip.borderRadius.resolve(TextDirection.rtl),
          start
              ? BorderRadius.horizontal(left: corner)
              : BorderRadius.horizontal(right: corner),
        );
        await tester.dragFrom(
          edge + Offset(direction * 220, 0),
          Offset(-direction * 200, 0),
        );
        await tester.pumpAndSettle();
        expect(target, findsNothing);
      },
    );
  }
}
