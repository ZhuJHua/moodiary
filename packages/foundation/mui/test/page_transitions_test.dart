import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/routes/page_transitions.dart';
import 'package:mui/testing.dart';

import 'support/back_gesture.dart';

final _theme = buildMuiTheme(brightness: Brightness.light);
const _radii = MuiRadii();
final _rounded = BorderRadius.horizontal(left: Radius.circular(_radii.md));

void main() {
  Widget host(
    TargetPlatform platform, {
    bool dialog = false,
    bool canPop = true,
  }) => MuiTestApp(
    theme: _theme,
    platform: platform,
    home: Builder(
      builder: (context) => MScaffold(
        body: SizedBox.expand(
          key: const Key('home'),
          child: Center(
            child: MButton(
              variant: .plain,
              onPressed: () => Navigator.of(context).push(
                MPageRoute<void>(
                  fullscreenDialog: dialog,
                  builder: (_) => PopScope(
                    canPop: canPop,
                    child: const MScaffold(
                      body: SizedBox.expand(key: Key('detail')),
                    ),
                  ),
                ),
              ),
              label: 'push',
            ),
          ),
        ),
      ),
    ),
  );

  Iterable<T> above<T extends Widget>(WidgetTester tester, String page) =>
      tester.widgetList<T>(
        find.ancestor(of: find.byKey(Key(page)), matching: find.byType(T)),
      );

  Color? scrimAbove(WidgetTester tester, String page) {
    final boxes = above<DecoratedBox>(
      tester,
      page,
    ).where((box) => box.position == DecorationPosition.foreground);
    if (boxes.isEmpty) return null;
    return (boxes.single.decoration as BoxDecoration).color;
  }

  double dxOf(WidgetTester tester, String page) =>
      tester.getTopLeft(find.byKey(Key(page))).dx;

  group('平台分工', () {
    test('桌面端转场 150 毫秒，Android 450 毫秒', () {
      Duration of(TargetPlatform platform) {
        final builder = muiPageTransitions(_theme.copyWith(platform: platform));
        expect(builder.reverseTransitionDuration, builder.transitionDuration);
        return builder.transitionDuration;
      }

      expect(of(.android), const Duration(milliseconds: 450));
      for (final platform in <TargetPlatform>[.macOS, .windows, .linux]) {
        expect(of(platform), const Duration(milliseconds: 150));
      }
    });
    for (final retain in [false, true]) {
      testWidgets('覆盖页面后保留状态 maintainState=$retain，Esc 关闭上层', (tester) async {
        await tester.pumpWidget(host(TargetPlatform.macOS));
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        unawaited(
          navigator.push(
            MPageRoute<void>(
              maintainState: retain,
              builder: (_) => const Text('covered'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final original = tester.element(find.text('covered'));
        unawaited(
          navigator.push(
            MPageRoute<void>(
              barrierDismissible: true,
              builder: (_) => const Text('cover'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(original.mounted, retain);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('cover'), findsNothing);
        expect(find.text('covered'), findsOneWidget);
      });
    }
    for (final canPop in [true, false]) {
      testWidgets('iOS 取消与完成滑动 canPop=$canPop', (tester) async {
        await tester.pumpWidget(host(TargetPlatform.iOS, canPop: canPop));
        await tester.tap(find.text('push'));
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(const Offset(10, 200));
        await gesture.moveBy(const Offset(40, 0));
        await gesture.moveBy(const Offset(100, 0));
        await tester.pump();
        expect(dxOf(tester, 'detail'), canPop ? greaterThan(0) : equals(0));
        if (canPop) expect(dxOf(tester, 'home'), lessThan(0));
        await tester.pump(const Duration(milliseconds: 250));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(dxOf(tester, 'detail'), closeTo(0, .001));
        await tester.dragFrom(const Offset(10, 200), const Offset(650, 0));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('detail')),
          canPop ? findsNothing : findsOneWidget,
        );
      });
    }

    testWidgets('iOS 全屏对话框从底部进入，底页保持原位', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.iOS, dialog: true));
      await tester.tap(find.text('push'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final position = tester.getTopLeft(find.byKey(const Key('detail')));
      expect(position.dx, 0);
      expect(position.dy, greaterThan(0));
      expect(dxOf(tester, 'home'), 0);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const Key('detail'))), Offset.zero);
    });

    testWidgets('减少动效时桌面页面立即可见', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(host(TargetPlatform.macOS));
      await tester.tap(find.text('push'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getTopLeft(find.byKey(const Key('detail'))), Offset.zero);
      expect(above<FadeTransition>(tester, 'detail').first.opacity.value, 1);
    });
    testWidgets('桌面页面从下方 4 像素淡入到原位', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.macOS));
      await tester.tap(find.text('push'));
      await tester.pump();
      double displacement() =>
          tester.getTopLeft(find.byKey(const Key('detail'))).dy;
      double opacity() =>
          above<FadeTransition>(tester, 'detail').first.opacity.value;
      await tester.pump(const Duration(milliseconds: 1));
      expect(displacement(), closeTo(4, 0.1));
      expect(opacity(), closeTo(0, 0.03));
      await tester.pump(const Duration(milliseconds: 74));
      expect(displacement(), allOf(greaterThan(0), lessThan(4)));
      expect(opacity(), allOf(greaterThan(0), lessThan(1)));
      await tester.pump(const Duration(milliseconds: 75));
      expect(displacement(), 0);
      expect(opacity(), 1);
    });
  });

  group('Android 非手势', () {
    testWidgets('按钮推入只横移四分之一屏并淡入', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.android));
      final width = tester.getSize(find.byKey(const Key('home'))).width;

      await tester.tap(find.text('push'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      final incoming = dxOf(tester, 'detail');
      expect(incoming, greaterThan(0));
      expect(incoming, lessThan(width * 0.25));

      expect(
        above<FadeTransition>(tester, 'detail').map((f) => f.opacity.value),
        isNotEmpty,
      );
      expect(scrimAbove(tester, 'home'), isNull);
      expect(
        above<ClipRSuperellipse>(tester, 'detail').map((c) => c.borderRadius),
        isNot(contains(_rounded)),
      );

      await tester.pumpAndSettle();
      expect(dxOf(tester, 'detail'), 0);
    });
  });

  group('Android 跟手', () {
    testWidgets('PopScope 阻止预测性返回', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.android, canPop: false));
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();
      await sendBackGesture(tester, 'startBackGesture');
      await sendBackGesture(tester, 'updateBackGestureProgress', progress: .6);
      expect(dxOf(tester, 'detail'), 0);
      await sendBackGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail')), findsOneWidget);
    });
    testWidgets('整屏跟手，旧页三分之一视差 + 压暗 + 左缘圆角', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.android));
      final width = tester.getSize(find.byKey(const Key('home'))).width;
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      await sendBackGesture(tester, 'startBackGesture');
      await sendBackGesture(tester, 'updateBackGestureProgress', progress: 0.4);

      expect(dxOf(tester, 'detail'), closeTo(width * 0.4, 0.5));
      expect(dxOf(tester, 'home'), closeTo(-width * 0.6 / 3, 0.5));

      final scrim = scrimAbove(tester, 'home')!;
      expect(scrim.a, greaterThan(0));
      expect(scrim.a, lessThanOrEqualTo(0.32));
      expect(scrim.withValues(alpha: 1), _theme.colors.scrim);

      expect(
        above<ClipRSuperellipse>(tester, 'detail').map((c) => c.borderRadius),
        contains(_rounded),
      );
    });

    testWidgets('提交后接着往外走，不回弹重放', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.android));
      final width = tester.getSize(find.byKey(const Key('home'))).width;
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      await sendBackGesture(tester, 'startBackGesture');
      await sendBackGesture(tester, 'updateBackGestureProgress', progress: 0.4);
      await sendBackGesture(tester, 'commitBackGesture');

      expect(dxOf(tester, 'detail'), greaterThanOrEqualTo(width * 0.4 - 0.5));

      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail')), findsNothing);
    });

    testWidgets('收尾是减速的，不是匀速跑到头', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.android));
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      await sendBackGesture(tester, 'startBackGesture');
      await sendBackGesture(tester, 'updateBackGestureProgress', progress: 0.3);
      await sendBackGesture(tester, 'commitBackGesture');
      await tester.pump(const Duration(milliseconds: 16));

      final detail = find.byKey(const Key('detail'));
      final steps = <double>[];
      var last = dxOf(tester, 'detail');
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (detail.evaluate().isEmpty) break;
        final now = dxOf(tester, 'detail');
        steps.add(now - last);
        last = now;
      }

      expect(steps.length, greaterThan(3));
      for (var i = 1; i < steps.length; i++) {
        expect(steps[i], lessThanOrEqualTo(steps[i - 1] + 0.01));
      }
      final half = steps.length ~/ 2;
      final head = steps.take(half).reduce((a, b) => a + b);
      final tail = steps.skip(half).reduce((a, b) => a + b);
      expect(head, greaterThan(tail * 1.5));
    });

    testWidgets('取消后退回原位', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.android));
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      await sendBackGesture(tester, 'startBackGesture');
      await sendBackGesture(tester, 'updateBackGestureProgress', progress: 0.4);
      await sendBackGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('detail')), findsOneWidget);
      expect(dxOf(tester, 'detail'), 0);
    });

    testWidgets('手一碰就提交（一次 update 都没有）也要走完收尾', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.android));
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      await sendBackGesture(tester, 'startBackGesture');
      await sendBackGesture(tester, 'commitBackGesture');
      await tester.pump(const Duration(milliseconds: 16));

      final width = tester.getSize(find.byType(MuiTestApp)).width;
      expect(dxOf(tester, 'detail'), greaterThan(0));
      expect(dxOf(tester, 'detail'), lessThan(width));

      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail')), findsNothing);
    });

    testWidgets('推入途中就能接手，横向位置接得上', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.android));
      await tester.tap(find.text('push'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      final at = dxOf(tester, 'detail');
      expect(at, greaterThan(0));

      await sendBackGesture(tester, 'startBackGesture');
      expect(dxOf(tester, 'detail'), closeTo(at, 0.5));

      await sendBackGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail')), findsNothing);
    });

    testWidgets('顶层没有探测器时，返回手势关掉的仍是顶层', (tester) async {
      await tester.pumpWidget(host(TargetPlatform.android));
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) =>
                const MScaffold(body: SizedBox.expand(key: Key('top'))),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await sendBackGesture(tester, 'startBackGesture');
      await sendBackGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('top')), findsNothing);
      expect(find.byKey(const Key('detail')), findsOneWidget);
    });

    testWidgets('RTL 预测性返回镜像滑动方向与右缘圆角', (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          theme: _theme,
          platform: TargetPlatform.android,
          builder: (_, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: Builder(
            builder: (context) => MScaffold(
              body: SizedBox.expand(
                key: const Key('home'),
                child: Center(
                  child: MButton(
                    variant: .plain,
                    onPressed: () => Navigator.of(context).push(
                      MPageRoute<void>(
                        builder: (_) => const MScaffold(
                          body: SizedBox.expand(key: Key('detail')),
                        ),
                      ),
                    ),
                    label: 'push',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final width = tester.getSize(find.byKey(const Key('home'))).width;

      // Non-gesture push enters from the left (< 0) in RTL.
      await tester.tap(find.text('push'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(dxOf(tester, 'detail'), lessThan(0));
      expect(dxOf(tester, 'detail'), greaterThan(-width * 0.25));
      await tester.pumpAndSettle();

      // Predictive back slides detail left (< 0), parallaxes home right (> 0),
      // and rounds the physical right edge.
      await sendBackGesture(tester, 'startBackGesture');
      await sendBackGesture(tester, 'updateBackGestureProgress', progress: 0.4);
      expect(dxOf(tester, 'detail'), closeTo(-width * 0.4, 0.5));
      expect(dxOf(tester, 'home'), closeTo(width * 0.6 / 3, 0.5));
      expect(
        above<ClipRSuperellipse>(tester, 'detail').map((c) => c.borderRadius),
        contains(BorderRadius.horizontal(right: Radius.circular(_radii.md))),
      );
    });
  });

  group('MediaQuery.disableAnimations', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      testWidgets('$platform 遵循 MediaQuery.disableAnimations', (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            theme: _theme,
            platform: platform,
            disableAnimations: true,
            home: Builder(
              builder: (context) => MScaffold(
                body: SizedBox.expand(
                  key: const Key('home'),
                  child: Center(
                    child: MButton(
                      variant: .plain,
                      onPressed: () => Navigator.of(context).push(
                        MPageRoute<void>(
                          builder: (_) => const MScaffold(
                            body: SizedBox.expand(key: Key('detail')),
                          ),
                        ),
                      ),
                      label: 'push',
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('push'));
        await tester.pump();
        expect(tester.getTopLeft(find.byKey(const Key('detail'))), Offset.zero);
        Navigator.of(tester.element(find.byKey(const Key('detail')))).pop();
        await tester.pump();
        expect(find.byKey(const Key('detail')), findsNothing);
      });
    }
  });

  testWidgets(
    'MPageRoute transitionDuration is safe before push and after dispose',
    (tester) async {
      final route = MPageRoute<void>(builder: (_) => const Text('Detail'));
      expect(route.transitionDuration, Duration.zero);
      expect(route.reverseTransitionDuration, Duration.zero);

      await tester.pumpWidget(
        const MuiTestApp(home: MScaffold(body: Text('Root'))),
      );
      final nav = Navigator.of(tester.element(find.text('Root')));
      nav.push(route);
      await tester.pumpAndSettle();
      nav.pop();
      await tester.pumpAndSettle();

      expect(route.navigator, isNull);
      expect(route.transitionDuration, Duration.zero);
      expect(route.reverseTransitionDuration, Duration.zero);
    },
  );
}
