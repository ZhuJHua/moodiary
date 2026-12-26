import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _AxTreeTestBinding extends AutomatedTestWidgetsFlutterBinding {
  final axTree = AxTreeVerifier();

  static _AxTreeTestBinding ensureInitialized() =>
      _instance ??= _AxTreeTestBinding();

  static _AxTreeTestBinding? _instance;

  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() =>
      axTree.wrap(super.createSemanticsUpdateBuilder());
}

void main() {
  final binding = _AxTreeTestBinding.ensureInitialized();
  final winOnly = TargetPlatformVariant.only(TargetPlatform.windows);

  setUp(() => binding.axTree.reset());

  Future<void> verifyAxTree(
    WidgetTester tester,
    Future<void> Function() run,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await run();
      expect(binding.axTree.batchCount, greaterThan(0));
      expect(binding.axTree.violations, isEmpty);
    } finally {
      semantics.dispose();
    }
  }

  Future<void> pumpWin(
    WidgetTester tester,
    Widget body, {
    GlobalKey<NavigatorState>? navigatorKey,
    TransitionBuilder? builder,
  }) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        platform: TargetPlatform.windows,
        navigatorKey: navigatorKey,
        builder: builder,
        home: MScaffold(body: body),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<TestGesture> createMouse(
    WidgetTester tester, {
    Offset at = Offset.zero,
  }) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: at);
    return mouse;
  }

  Future<void> hover(
    WidgetTester tester,
    TestGesture mouse,
    Finder target,
    String expectedTip,
  ) async {
    await mouse.moveTo(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(expectedTip, findRichText: true), findsOneWidget);
  }

  group('AXTree semantics integrity', () {
    testWidgets(
      'tooltips, attached popover, focus rings, and circle button keep AXTree intact',
      (tester) => verifyAxTree(tester, () async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 600);
        addTearDown(tester.view.reset);

        final popover = OverlayPortalController();
        var circlePresses = 0;
        await pumpWin(
          tester,
          Center(
            child: Semantics(
              container: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MIconButton(
                    tooltip: 'Search',
                    icon: const Icon(LucideIcons.search),
                    onPressed: () {},
                  ),
                  MIconButton(
                    tooltip: 'Settings',
                    icon: const Icon(LucideIcons.settings),
                    onPressed: () {},
                  ),
                  const MTooltip(
                    message: 'Undo',
                    child: MInkWell(
                      enabled: false,
                      child: SizedBox.square(
                        dimension: 32,
                        child: Icon(LucideIcons.undo2, size: 16),
                      ),
                    ),
                  ),
                  const MTooltip(
                    message: 'Redo',
                    child: MInkWell(
                      enabled: false,
                      child: SizedBox.square(
                        dimension: 32,
                        child: Icon(LucideIcons.redo2, size: 16),
                      ),
                    ),
                  ),
                  MAttachedPopover(
                    controller: popover,
                    width: 220,
                    builder: (_) => const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Context details'),
                    ),
                    child: MTooltip(
                      message: 'Context window',
                      child: MInkWell(
                        onTap: popover.toggle,
                        child: const SizedBox.square(
                          dimension: 32,
                          child: Icon(LucideIcons.gauge, size: 16),
                        ),
                      ),
                    ),
                  ),
                  MCircleButton(
                    tooltip: 'Send',
                    icon: const Icon(LucideIcons.send),
                    onPressed: () => circlePresses++,
                  ),
                ],
              ),
            ),
          ),
        );

        final sendNode = find.semantics.byLabel('Send');
        expect(
          sendNode.evaluate().single,
          isSemantics(
            label: 'Send',
            isButton: true,
            isEnabled: true,
            hasEnabledState: true,
            hasTapAction: true,
          ),
        );
        tester.semantics.tap(sendNode);
        expect(circlePresses, 1);

        final mouse = await createMouse(tester);
        await hover(tester, mouse, find.byIcon(LucideIcons.undo2), 'Undo');
        await hover(tester, mouse, find.byIcon(LucideIcons.redo2), 'Redo');
        final gauge = find.byIcon(LucideIcons.gauge);
        await hover(tester, mouse, gauge, 'Context window');
        await tester.tap(gauge);
        await tester.pumpAndSettle();
        expect(find.text('Context details'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        await hover(tester, mouse, find.byType(MCircleButton), 'Send');
        await mouse.moveTo(Offset.zero);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.byType(CompositedTransformFollower), findsOneWidget);
        tester.view.physicalSize = const Size(640, 480);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.byType(CompositedTransformFollower), findsOneWidget);
      }),
      variant: winOnly,
    );

    testWidgets(
      'MLineChart tooltip inspection keeps anchor in semantics tree',
      (tester) => verifyAxTree(tester, () async {
        await pumpWin(
          tester,
          Center(
            child: SizedBox(
              width: 300,
              child: MLineChart(
                values: const [1, null, 3],
                yMin: 0,
                yMax: 4,
                pointColor: (_, _) => MColors.black,
                tooltipBuilder: (i, v) => Text('point $i: $v'),
                onPointSelected: (_) {},
                semanticsLabel: 'Trend',
              ),
            ),
          ),
        );

        final start = tester.getTopLeft(find.byType(MLineChart));
        final mouse = await createMouse(
          tester,
          at: start + const Offset(17, 144),
        );
        await tester.pumpAndSettle();
        expect(find.text('point 0: 1.0'), findsOneWidget);

        await mouse.moveTo(start + const Offset(290, 60));
        await tester.pumpAndSettle();
        expect(find.text('point 2: 3.0'), findsOneWidget);
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
      }),
      variant: winOnly,
    );

    testWidgets(
      'MToastHost toast and snackbar with focused action leave zero orphans',
      (tester) => verifyAxTree(tester, () async {
        final navigatorKey = GlobalKey<NavigatorState>();
        await pumpWin(
          tester,
          Center(
            child: MIconButton(
              tooltip: 'Delete',
              icon: const Icon(LucideIcons.trash2),
              onPressed: () {},
            ),
          ),
          navigatorKey: navigatorKey,
          builder: (_, child) =>
              MToastHost(navigatorKey: navigatorKey, child: child!),
        );

        final context = tester.element(find.byType(MScaffold));
        toast.info(message: 'Saved');
        MSnackbar.show(
          context,
          message: 'Deleted',
          duration: null,
          action: MSnackbarAction(label: 'Undo', onPressed: () {}),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Saved'), findsOneWidget);
        expect(find.text('Deleted'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        MSnackbar.dismiss(context);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
      }),
      variant: winOnly,
    );

    testWidgets(
      'MInkWell focus ring inside ExcludeSemantics unmounts safely',
      (tester) => verifyAxTree(tester, () async {
        Widget buildTarget() => SingleChildScrollView(
          child: Semantics(
            button: true,
            label: 'Close',
            excludeSemantics: true,
            onTap: () {},
            child: MInkWell(
              semanticButton: false,
              onTap: () {},
              child: const SizedBox.square(dimension: 32),
            ),
          ),
        );

        // Unmount immediately after overlay insertion before follower builds.
        await pumpWin(tester, buildTarget());
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        // Unmount while clipped in a scrollable viewport.
        await pumpWin(tester, buildTarget());
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.byType(CompositedTransformFollower), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }),
      variant: winOnly,
    );
  });
}
