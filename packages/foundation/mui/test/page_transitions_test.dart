import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/routes/page_transitions.dart';
import 'package:mui/testing.dart';

import 'support/back_gesture.dart';

final _theme = buildMuiTheme(brightness: Brightness.light);
const _radii = MuiRadii();

Widget _host(
  TargetPlatform platform, {
  bool dialog = false,
  bool canPop = true,
  bool disableAnimations = false,
  TextDirection? textDirection,
}) => MuiTestApp(
  theme: _theme,
  platform: platform,
  disableAnimations: disableAnimations,
  builder: textDirection == null
      ? null
      : (_, child) =>
            Directionality(textDirection: textDirection, child: child!),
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

double _dxOf(WidgetTester tester, String page) =>
    tester.getTopLeft(find.byKey(Key(page))).dx;

Iterable<BorderRadiusGeometry> _clipsOf(WidgetTester tester, String page) =>
    tester
        .widgetList<ClipRSuperellipse>(
          find.ancestor(
            of: find.byKey(Key(page)),
            matching: find.byType(ClipRSuperellipse),
          ),
        )
        .map((c) => c.borderRadius);

void main() {
  group('platform transitions and route lifecycle', () {
    test('uses 150ms on desktop and 450ms on Android', () {
      Duration of(TargetPlatform p) {
        final b = muiPageTransitions(_theme.copyWith(platform: p));
        expect(b.reverseTransitionDuration, b.transitionDuration);
        return b.transitionDuration;
      }

      expect(of(.android), const Duration(milliseconds: 450));
      for (final p in const <TargetPlatform>[.macOS, .windows, .linux]) {
        expect(of(p), const Duration(milliseconds: 150));
      }
    });

    testWidgets(
      'honors maintainState and Escape dismissal on barrierDismissible route',
      (tester) async {
        for (final retain in [false, true]) {
          await tester.pumpWidget(_host(TargetPlatform.macOS));
          final nav = tester.state<NavigatorState>(find.byType(Navigator));
          unawaited(
            nav.push(
              MPageRoute<void>(
                maintainState: retain,
                builder: (_) => const Text('covered'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final covered = tester.element(find.text('covered'));
          unawaited(
            nav.push(
              MPageRoute<void>(
                barrierDismissible: true,
                builder: (_) => const Text('cover'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(covered.mounted, retain);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text('cover'), findsNothing);
          expect(find.text('covered'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'iOS swipe respects PopScope, fullscreenDialog enters vertically, and disableAnimations skips transitions',
      (tester) async {
        for (final canPop in [true, false]) {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(_host(TargetPlatform.iOS, canPop: canPop));
          await tester.tap(find.text('push'));
          await tester.pumpAndSettle();
          await tester.dragFrom(const Offset(10, 200), const Offset(650, 0));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('detail')),
            canPop ? findsNothing : findsOneWidget,
          );
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(_host(TargetPlatform.iOS, dialog: true));
        await tester.tap(find.text('push'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final pos = tester.getTopLeft(find.byKey(const Key('detail')));
        expect((pos.dx, _dxOf(tester, 'home')), (0, 0));
        expect(pos.dy, greaterThan(0));
        await tester.pumpAndSettle();

        for (final p in const [TargetPlatform.android, TargetPlatform.macOS]) {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(_host(p, disableAnimations: true));
          await tester.tap(find.text('push'));
          await tester.pump();
          expect(
            tester.getTopLeft(find.byKey(const Key('detail'))),
            Offset.zero,
          );
          Navigator.of(tester.element(find.byKey(const Key('detail')))).pop();
          await tester.pump();
          expect(find.byKey(const Key('detail')), findsNothing);
        }
      },
    );
  });

  group('Android predictive back and RTL', () {
    testWidgets(
      'non-gesture push slides a quarter screen; predictive back tracks, cancels, and commits',
      (tester) async {
        await tester.pumpWidget(_host(TargetPlatform.android));
        final width = tester.getSize(find.byKey(const Key('home'))).width;

        await tester.tap(find.text('push'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(_dxOf(tester, 'detail'), inExclusiveRange(0, width * 0.25));
        await tester.pumpAndSettle();

        await sendBackGesture(tester, 'startBackGesture');
        await sendBackGesture(
          tester,
          'updateBackGestureProgress',
          progress: 0.4,
        );
        expect(_dxOf(tester, 'detail'), closeTo(width * 0.4, 0.5));
        expect(_dxOf(tester, 'home'), closeTo(-width * 0.6 / 3, 0.5));
        expect(
          _clipsOf(tester, 'detail'),
          contains(BorderRadius.horizontal(left: Radius.circular(_radii.md))),
        );

        await sendBackGesture(tester, 'cancelBackGesture');
        await tester.pumpAndSettle();
        expect(_dxOf(tester, 'detail'), 0);

        await sendBackGesture(tester, 'startBackGesture');
        await sendBackGesture(
          tester,
          'updateBackGestureProgress',
          progress: 0.4,
        );
        await sendBackGesture(tester, 'commitBackGesture');
        expect(
          _dxOf(tester, 'detail'),
          greaterThanOrEqualTo(width * 0.4 - 0.5),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('detail')), findsNothing);
      },
    );

    testWidgets(
      'PopScope blocks predictive back and RTL mirrors slide and edge rounding',
      (tester) async {
        await tester.pumpWidget(_host(TargetPlatform.android, canPop: false));
        await tester.tap(find.text('push'));
        await tester.pumpAndSettle();
        await sendBackGesture(tester, 'startBackGesture');
        await sendBackGesture(
          tester,
          'updateBackGestureProgress',
          progress: .6,
        );
        expect(_dxOf(tester, 'detail'), 0);
        await sendBackGesture(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('detail')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _host(TargetPlatform.android, textDirection: TextDirection.rtl),
        );
        final width = tester.getSize(find.byKey(const Key('home'))).width;
        await tester.tap(find.text('push'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(_dxOf(tester, 'detail'), inExclusiveRange(-width * 0.25, 0));
        await tester.pumpAndSettle();

        await sendBackGesture(tester, 'startBackGesture');
        await sendBackGesture(
          tester,
          'updateBackGestureProgress',
          progress: 0.4,
        );
        expect(_dxOf(tester, 'detail'), closeTo(-width * 0.4, 0.5));
        expect(_dxOf(tester, 'home'), closeTo(width * 0.6 / 3, 0.5));
        expect(
          _clipsOf(tester, 'detail'),
          contains(BorderRadius.horizontal(right: Radius.circular(_radii.md))),
        );
      },
    );
  });
}
