import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _body = SizedBox.expand(key: ValueKey('body'));
const _bar = SizedBox(height: 76, key: ValueKey('bottom'));
const _fab = SizedBox.square(dimension: 40, key: ValueKey('fab'));
const _padding = EdgeInsets.fromLTRB(3, 24, 0, 12);

Widget _app(
  Widget home, {
  double keyboard = 0,
  EdgeInsets padding = _padding,
  TextDirection direction = TextDirection.ltr,
}) => MuiTestApp(
  builder: (context, child) => Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(
        padding: padding.copyWith(bottom: keyboard > 0 ? 0 : padding.bottom),
        viewPadding: padding,
        viewInsets: EdgeInsets.only(bottom: keyboard),
      ),
      child: child!,
    ),
  ),
  home: home,
);

void main() {
  group('layout and insets', () {
    testWidgets('lays out appBar, body, bottomBar, and FAB in LTR and RTL', (
      tester,
    ) async {
      const bar = MAppBar();
      await tester.pumpWidget(
        _app(
          const MScaffold(appBar: bar, body: _body, bottomBar: _bar, fab: _fab),
        ),
      );
      expect(tester.getRect(find.byWidget(bar)).height, 56 + _padding.top);
      expect(
        tester.getRect(find.byWidget(_body)),
        const Rect.fromLTRB(0, 80, 800, 524),
      );
      expect(
        tester.getRect(find.byWidget(_bar)),
        const Rect.fromLTWH(0, 524, 800, 76),
      );
      expect(
        tester.getBottomRight(find.byWidget(_fab)),
        const Offset(784, 508),
      );

      await tester.pumpWidget(
        _app(
          const MScaffold(body: _body, fab: _fab),
          padding: const EdgeInsets.fromLTRB(28, 24, 10, 12),
          direction: .rtl,
        ),
      );
      expect(tester.getBottomLeft(find.byWidget(_fab)), const Offset(44, 572));
    });

    testWidgets(
      'extendBody and extendBodyBehindAppBar forward bar extents into padding',
      (tester) async {
        const appBar = PreferredSize(
          preferredSize: Size.fromHeight(60),
          child: SizedBox(height: 42),
        );
        for (final (extend, behind) in [
          (false, false),
          (true, false),
          (false, true),
          (true, true),
        ]) {
          await tester.pumpWidget(
            _app(
              MScaffold(
                appBar: appBar,
                bottomBar: _bar,
                body: _body,
                extendBody: extend,
                extendBodyBehindAppBar: behind,
              ),
            ),
          );
          expect(
            tester.getRect(find.byWidget(_body)),
            Rect.fromLTRB(0, behind ? 0 : 42, 800, extend ? 600 : 524),
          );
          expect(
            MediaQuery.paddingOf(tester.element(find.byWidget(_body))),
            EdgeInsets.only(
              left: 3,
              top: behind ? 42 : 0,
              bottom: extend ? 76 : 0,
            ),
          );
        }
      },
    );

    testWidgets('avoidKeyboard adjusts body, FAB, and overrides extendBody', (
      tester,
    ) async {
      for (final avoid in [true, false]) {
        await tester.pumpWidget(
          _app(
            MScaffold(
              body: _body,
              bottomBar: _bar,
              fab: _fab,
              avoidKeyboard: avoid,
            ),
            keyboard: 200,
          ),
        );
        final bottom = avoid ? 400.0 : 524.0;
        expect(tester.getRect(find.byWidget(_body)).bottom, bottom);
        expect(
          tester.getBottomRight(find.byWidget(_fab)),
          Offset(784, bottom - 16),
        );
        expect(
          MediaQuery.viewInsetsOf(tester.element(find.byWidget(_body))).bottom,
          avoid ? 0 : 200,
        );
      }

      await tester.pumpWidget(
        _app(
          const MScaffold(extendBody: true, bottomBar: _bar, body: _body),
          keyboard: 200,
        ),
      );
      expect(tester.getRect(find.byWidget(_body)).bottom, 400);
      expect(
        MediaQuery.paddingOf(tester.element(find.byWidget(_body))).bottom,
        0,
      );
    });
  });

  group('scroll integration', () {
    testWidgets('forwards body scroll updates to ScrollNotificationObserver', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          MScaffold(body: ListView(children: const [SizedBox(height: 1600)])),
        ),
      );
      final list = find.byType(ListView);
      final observer = ScrollNotificationObserver.of(tester.element(list));
      var updates = 0;
      void onScroll(ScrollNotification n) {
        if (n is ScrollUpdateNotification) updates++;
      }

      observer.addListener(onScroll);
      try {
        await tester.drag(list, const Offset(0, -150));
        await tester.pumpAndSettle();
        expect(updates, greaterThan(0));
      } finally {
        observer.removeListener(onScroll);
      }
    });

    testWidgets('iOS status bar tap scrolls the primary controller to top', (
      tester,
    ) async {
      final primary = ScrollController();
      addTearDown(primary.dispose);
      await tester.pumpWidget(
        MuiTestApp(
          platform: TargetPlatform.iOS,
          padding: _padding,
          home: PrimaryScrollController(
            controller: primary,
            child: MScaffold(
              body: ListView(
                primary: true,
                children: const [SizedBox(height: 2000)],
              ),
            ),
          ),
        ),
      );
      primary.jumpTo(500);
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.statusBar.name,
        SystemChannels.statusBar.codec.encodeMethodCall(
          const MethodCall('handleScrollToTop'),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(primary.offset, 0);
    });
  });
}
