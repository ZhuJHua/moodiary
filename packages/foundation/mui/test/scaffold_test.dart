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
  MuiDensity density = const MuiDensity.touch(),
  double keyboard = 0,
  EdgeInsets padding = _padding,
}) => MuiTestApp(
  density: density,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      padding: padding.copyWith(bottom: keyboard > 0 ? 0 : padding.bottom),
      viewPadding: padding,
      viewInsets: EdgeInsets.only(bottom: keyboard),
    ),
    child: child!,
  ),
  home: home,
);

void main() {
  testWidgets('body observer receives scroll updates', (tester) async {
    await tester.pumpWidget(
      _app(MScaffold(body: ListView(children: const [SizedBox(height: 1600)]))),
    );
    final list = find.byType(ListView);
    final observer = ScrollNotificationObserver.of(tester.element(list));
    expect(
      find.descendant(
        of: find.byType(MScaffold),
        matching: find.byWidget(observer.widget),
      ),
      findsOneWidget,
    );
    var updates = 0;
    void onScroll(ScrollNotification notification) {
      if (notification is ScrollUpdateNotification) updates++;
    }

    observer.addListener(onScroll);
    await tester.drag(list, const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(updates, greaterThan(0));
    observer.removeListener(onScroll);
  });

  for (final (density, height) in [
    (const MuiDensity.touch(), 56.0),
    (const MuiDensity.pointer(), 48.0),
  ]) {
    testWidgets('${density.mode} body follows the measured toolbar', (
      tester,
    ) async {
      const bar = MAppBar();
      await tester.pumpWidget(
        _app(
          const MScaffold(appBar: bar, body: _body),
          density: density,
        ),
      );
      expect(tester.getRect(find.byWidget(bar)).height, height + _padding.top);
      expect(tester.getRect(find.byWidget(_body)).top, height + _padding.top);
    });
  }

  testWidgets(
    'extended body receives measured extents and relayouts when only padding changes',
    (tester) async {
      for (final (extend, behind, top, bottom) in [
        (false, false, 42.0, 76.0),
        (true, false, 42.0, 76.0),
        (false, true, 42.0, 76.0),
        (true, true, 42.0, 76.0),
        (true, true, 35.0, 82.0),
      ]) {
        final appBar = PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: SizedBox(height: top),
        );
        final bottomBar = SizedBox(height: bottom);
        await tester.pumpWidget(
          _app(
            MScaffold(
              appBar: appBar,
              bottomBar: bottomBar,
              body: _body,
              extendBody: extend,
              extendBodyBehindAppBar: behind,
            ),
          ),
        );
        final rect = tester.getRect(find.byWidget(_body));
        expect(
          rect,
          Rect.fromLTRB(0, behind ? 0 : top, 800, extend ? 600 : 600 - bottom),
        );
        expect(
          MediaQuery.paddingOf(tester.element(find.byWidget(_body))),
          EdgeInsets.only(
            left: 3,
            top: behind ? top : 0,
            bottom: extend ? bottom : 0,
          ),
        );
        expect(
          MediaQuery.paddingOf(tester.element(find.byWidget(bottomBar))),
          _padding.copyWith(top: 0),
        );
        expect(
          MediaQuery.paddingOf(tester.element(find.byWidget(appBar))),
          _padding.copyWith(bottom: 0),
        );
      }
      await tester.pumpWidget(_app(const MScaffold(body: _body, fab: _fab)));
      expect(
        MediaQuery.paddingOf(tester.element(find.byWidget(_body))),
        _padding,
      );
      expect(
        tester.getBottomRight(find.byWidget(_fab)),
        const Offset(784, 572),
      );
    },
  );

  for (final avoid in [true, false]) {
    testWidgets('keyboard geometry with avoidKeyboard=$avoid', (tester) async {
      for (final keyboard in [0.0, 30.0, 200.0]) {
        await tester.pumpWidget(
          _app(
            MScaffold(
              body: _body,
              bottomBar: _bar,
              fab: _fab,
              avoidKeyboard: avoid,
            ),
            keyboard: keyboard,
          ),
        );
        final bottom = avoid && keyboard > 76 ? 600 - keyboard : 524.0;
        expect(tester.getRect(find.byWidget(_body)).bottom, bottom);
        expect(
          tester.getBottomRight(find.byWidget(_fab)),
          Offset(784, bottom - 16),
        );
        expect(
          tester.getRect(find.byWidget(_bar)),
          const Rect.fromLTWH(0, 524, 800, 76),
        );
        expect(
          MediaQuery.viewInsetsOf(tester.element(find.byWidget(_body))).bottom,
          avoid ? 0 : keyboard,
        );
        await tester.pumpWidget(
          _app(
            MScaffold(body: _body, fab: _fab, avoidKeyboard: avoid),
            keyboard: keyboard,
          ),
        );
        final fabBottom = avoid && keyboard > 0 ? 584 - keyboard : 572.0;
        expect(
          tester.getBottomRight(find.byWidget(_fab)),
          Offset(784, fabBottom),
        );
      }
    });
  }

  testWidgets('FAB avoids the right safe area with the keyboard open', (
    tester,
  ) async {
    for (final right in [0.0, 28.0]) {
      await tester.pumpWidget(
        _app(
          const MScaffold(body: _body, fab: _fab),
          keyboard: 200,
          padding: _padding.copyWith(right: right),
        ),
      );
      expect(
        tester.getBottomRight(find.byWidget(_fab)),
        Offset(784 - right, 384),
      );
    }
  });

  testWidgets('keyboard taller than the bar overrides extendBody', (
    tester,
  ) async {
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

  testWidgets('iOS status bar scrolls the foreground primary controller', (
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

  testWidgets('FAB positions at bottom-start (physical bottom-left) in RTL', (
    tester,
  ) async {
    for (final left in [0.0, 28.0]) {
      await tester.pumpWidget(
        MuiTestApp(
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: EdgeInsets.fromLTRB(left, 24, 10, 12),
                viewPadding: EdgeInsets.fromLTRB(left, 24, 10, 12),
              ),
              child: child!,
            ),
          ),
          home: const MScaffold(body: _body, fab: _fab),
        ),
      );
      expect(tester.getBottomLeft(find.byWidget(_fab)), Offset(16 + left, 572));
    }
  });
}
