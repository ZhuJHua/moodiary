import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

import 'support/back_gesture.dart';

const _panel = Key('sheet content');
const _content = SizedBox(key: _panel, height: 240);

Future<List<int?>> _open(
  WidgetTester tester, {
  double width = 390,
  MuiDensity density = const MuiDensity.touch(),
  bool enableDrag = true,
  bool barrierDismissible = true,
  bool showHandle = true,
  bool? disableAnimations,
  AnimationStyle? animationStyle,
  bool settle = true,
  WidgetBuilder? builder,
  FakeViewPadding padding = FakeViewPadding.zero,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  tester.view.padding = padding;
  tester.view.viewPadding = padding;
  addTearDown(tester.view.reset);
  final results = <int?>[];
  await tester.pumpWidget(
    MuiTestApp(
      locale: const Locale('en'),
      density: density,
      home: Navigator(
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (context, _, _) => MuiTheme(
            data: buildMuiTheme(brightness: .dark, density: density),
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: disableAnimations),
              child: Builder(
                builder: (context) => Center(
                  child: MButton(
                    variant: .plain,
                    label: 'open',
                    onPressed: () async {
                      results.add(
                        await MSheet.show<int>(
                          context,
                          width: 320,
                          enableDrag: enableDrag,
                          barrierDismissible: barrierDismissible,
                          showHandle: showHandle,
                          animationStyle: animationStyle,
                          builder: builder ?? (_) => _content,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return results;
}

void main() {
  final panel = find.byKey(_panel);

  testWidgets('bottom sheet stays capped when the window widens', (
    tester,
  ) async {
    await _open(tester);
    expect(tester.getSize(panel).width, 390);
    tester.view.physicalSize = const Size(1600, 800);
    await tester.pumpAndSettle();
    expect(tester.getSize(panel).width, 640);
    expect(tester.getCenter(panel).dx, 800);
  });

  const touch = MuiDensity.touch(), pointer = MuiDensity.pointer();
  for (final (name, width, density) in [
    ('bottom', 840.0, touch),
    ('centered in a narrow window', 400.0, pointer),
    ('centered', 840.0, pointer),
  ]) {
    testWidgets(
      '$name uses root navigator, captured theme and returns the action',
      (tester) async {
        final results = await _open(
          tester,
          width: width,
          density: density,
          builder: (context) => SizedBox(
            key: _panel,
            height: 100,
            child: Column(
              children: [
                const Text('unstyled body'),
                MButton(
                  variant: .plain,
                  label: 'choose',
                  onPressed: () => Navigator.pop(context, 42),
                ),
              ],
            ),
          ),
        );
        final context = tester.element(panel);
        expect(context.theme.brightness, Brightness.dark);
        expect(
          ModalRoute.of(context)!.navigator,
          same(Navigator.of(context, rootNavigator: true)),
        );
        final rect = tester.getRect(panel);
        if (name == 'bottom') {
          final corners = BorderRadius.vertical(
            top: Radius.circular(context.theme.containerRadius(.modal)),
          );
          final surface = tester.widget<DecoratedBox>(
            find.ancestor(of: panel, matching: find.byType(DecoratedBox)).first,
          );
          final decoration = surface.decoration as ShapeDecoration;
          expect(decoration.color, context.theme.colors.raised);
          expect(
            decoration.shape,
            RoundedSuperellipseBorder(borderRadius: corners),
          );
          final clip = tester.widget<ClipRSuperellipse>(
            find
                .ancestor(of: panel, matching: find.byType(ClipRSuperellipse))
                .first,
          );
          expect(clip.borderRadius, corners);
          expect(MuiRadius.of(context), corners);
          expect(rect, const Rect.fromLTWH(100, 700, 640, 100));
        } else {
          final textFinder = find.text('unstyled body');
          final textContext = tester.element(textFinder);
          expect(
            DefaultTextStyle.of(textContext).style,
            context.theme.typography.bodyMedium.text,
          );
          final richText = tester.widget<RichText>(
            find.descendant(of: textFinder, matching: find.byType(RichText)),
          );
          expect(richText.text.style?.color, context.theme.colors.text);
          expect(
            MSurface.backgroundColorOf(context),
            context.theme.colors.raised,
          );
          expect(rect.center, Offset(width / 2, 400));
          expect(rect.width, 320);
        }
        await tester.tap(find.text('choose'));
        await tester.pumpAndSettle();
        expect(results, [42]);
      },
    );
  }

  for (final (name, width, density) in [
    ('bottom', 390.0, touch),
    ('centered', 720.0, pointer),
  ]) {
    testWidgets(
      '$name reduced motion overrides caller animation durations on push and pop',
      (tester) async {
        final results = await _open(
          tester,
          width: width,
          density: density,
          disableAnimations: true,
          settle: false,
          animationStyle: const AnimationStyle(
            duration: Duration(seconds: 5),
            reverseDuration: Duration(seconds: 3),
          ),
        );
        final route = ModalRoute.of(tester.element(panel))!;
        expect(route.transitionDuration, Duration.zero);
        expect(route.reverseTransitionDuration, Duration.zero);
        expect(route.animation!.status, AnimationStatus.completed);
        if (name == 'centered') {
          final initialCenter = tester.getCenter(panel);
          tester.view.viewInsets = const FakeViewPadding(bottom: 200);
          await tester.pump();
          expect(tester.getCenter(panel), initialCenter - const Offset(0, 100));
          tester.view.viewInsets = FakeViewPadding.zero;
          await tester.pump();
          expect(tester.getCenter(panel), initialCenter);
        }
        Navigator.pop(tester.element(panel), 7);
        await tester.pump();
        expect(results, [7]);
        expect(panel, findsNothing);
      },
    );

    testWidgets(
      '$name predictive back previews, cancels, obeys PopScope and commits once',
      (tester) async {
        final canPop = ValueNotifier(false);
        addTearDown(canPop.dispose);
        final results = await _open(
          tester,
          width: width,
          density: density,
          barrierDismissible: false,
          builder: (_) => ValueListenableBuilder(
            valueListenable: canPop,
            builder: (_, allow, _) => PopScope(canPop: allow, child: _content),
          ),
        );
        final route = ModalRoute.of(tester.element(panel))!;
        final resting = tester.getRect(panel);
        await sendBackGesture(tester, 'startBackGesture', touchY: 320);
        await sendBackGesture(
          tester,
          'updateBackGestureProgress',
          progress: .6,
          touchY: 320,
        );
        await sendBackGesture(tester, 'commitBackGesture', touchY: 320);
        await tester.pumpAndSettle();
        expect(route.animation!.value, 1);
        expect(results, isEmpty);
        canPop.value = true;
        await tester.pump();
        await sendBackGesture(tester, 'startBackGesture', touchY: 320);
        await sendBackGesture(
          tester,
          'updateBackGestureProgress',
          progress: .4,
          touchY: 320,
        );
        expect(route.animation!.value, closeTo(.6, .001));
        if (name == 'bottom') {
          expect(
            tester.getTopLeft(panel).dy,
            closeTo(resting.top + (resting.height + 12) * .4, .01),
          );
        }
        await sendBackGesture(tester, 'cancelBackGesture', touchY: 320);
        await tester.pumpAndSettle();
        expect(tester.getRect(panel), resting);
        expect(results, isEmpty);
        await sendBackGesture(tester, 'startBackGesture', touchY: 320);
        await sendBackGesture(
          tester,
          'updateBackGestureProgress',
          progress: .4,
          touchY: 320,
        );
        await sendBackGesture(tester, 'commitBackGesture', touchY: 320);
        await tester.pumpAndSettle();
        expect(results, [null]);
        expect(panel, findsNothing);
      },
    );
  }

  testWidgets('centered sheet consumes safe area and loops keyboard focus', (
    tester,
  ) async {
    final first = FocusNode(), last = FocusNode();
    addTearDown(first.dispose);
    addTearDown(last.dispose);
    await _open(
      tester,
      width: 720,
      density: pointer,
      padding: const FakeViewPadding(top: 64, bottom: 16),
      builder: (context) => SizedBox(
        key: _panel,
        height: 1000,
        child: Column(
          children: [
            Focus(
              focusNode: first,
              autofocus: true,
              child: const Text('first'),
            ),
            Focus(focusNode: last, child: const Text('last')),
          ],
        ),
      ),
    );
    expect(tester.getRect(panel), const Rect.fromLTRB(200, 88, 520, 760));
    expect(MediaQuery.paddingOf(tester.element(panel)), EdgeInsets.zero);
    expect(first.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(last.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(first.hasPrimaryFocus, isTrue);
  });

  testWidgets('compact sheet consumes IME and bottom safe area exactly once', (
    tester,
  ) async {
    await _open(
      tester,
      padding: const FakeViewPadding(bottom: 32),
      builder: (_) => const SafeArea(child: _content),
    );
    expect(tester.getBottomLeft(panel).dy, 768);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    tester.view.padding = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    final context = tester.element(panel);
    expect(tester.getBottomLeft(panel).dy, 500);
    expect(MediaQuery.viewInsetsOf(context).bottom, 0);
    expect(MediaQuery.viewPaddingOf(context).bottom, 0);
    tester.view.viewInsets = FakeViewPadding.zero;
    tester.view.padding = const FakeViewPadding(bottom: 32);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(panel).dy, 768);
  });

  testWidgets('compact route name, scrim and handle have distinct semantics', (
    tester,
  ) async {
    await _open(tester);
    expect(find.bySemanticsLabel('Bottom sheet'), findsOneWidget);
    final scrim = tester.getSemantics(find.bySemanticsLabel('Dismiss'));
    expect(scrim.hintOverrides?.onTapHint, 'Close Bottom sheet');
    final handle = find.bySemanticsLabel('Close');
    expect(tester.getSize(handle), const Size.square(48));
    tester.semantics.tap(find.semantics.byLabel('Close'));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });

  for (final (speed, closes) in [(650.0, false), (750.0, true)]) {
    testWidgets('compact drag at $speed px/s below half height', (
      tester,
    ) async {
      final results = await _open(tester, showHandle: false);
      expect(find.bySemanticsLabel('Close'), findsNothing);
      final before = tester.getRect(panel);
      await tester.flingFrom(
        before.topCenter + const Offset(0, 8),
        const Offset(0, 85),
        speed,
      );
      await tester.pumpAndSettle();
      expect(results, closes ? [null] : isEmpty);
      if (!closes) expect(tester.getRect(panel), before);
    });
  }

  for (final distance in [132.0, 144.0, 156.0]) {
    testWidgets('slow handle drag of $distance around half the panel height', (
      tester,
    ) async {
      final results = await _open(tester);
      final before = tester.getRect(panel);
      final start = before.topCenter - const Offset(0, 24);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(Offset(0, distance));
      await tester.pump();
      expect(tester.getTopLeft(panel).dy - before.top, closeTo(distance, 1));
      await tester.pump(const Duration(milliseconds: 250));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(results, distance > 144 ? [null] : isEmpty);
      if (distance <= 144) expect(tester.getRect(panel), before);
    });
  }

  testWidgets('a cancelled drag or a vetoed dismissal restores the panel', (
    tester,
  ) async {
    final results = await _open(
      tester,
      builder: (_) => const PopScope(canPop: false, child: _content),
    );
    final resting = tester.getRect(panel);
    for (final cancel in [true, false]) {
      final gesture = await tester.startGesture(
        resting.topCenter - const Offset(0, 24),
      );
      await gesture.moveBy(const Offset(0, 200));
      await tester.pump();
      expect(tester.getTopLeft(panel).dy, closeTo(resting.top + 200, .01));
      if (cancel) {
        await gesture.cancel();
      } else {
        await gesture.up();
      }
      await tester.pumpAndSettle();
      expect(tester.getRect(panel), resting);
      expect(results, isEmpty);
    }
  });

  testWidgets(
    'disabling drag blocks body drag and handle dismissal while leaving scrim dismissible',
    (tester) async {
      final results = await _open(tester, enableDrag: false);
      expect(find.bySemanticsLabel('Close'), findsNothing);
      final before = tester.getRect(panel);
      await tester.dragFrom(before.topCenter, const Offset(0, 180));
      await tester.pumpAndSettle();
      expect(tester.getRect(panel), before);
      expect(results, isEmpty);
      await tester.dragFrom(
        before.topCenter - const Offset(0, 6),
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(panel), before);
      expect(results, isEmpty);
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(results, [null]);
    },
  );

  for (final enableDrag in [true, false]) {
    testWidgets(
      'barrierDismissible=false blocks scrim, body drag and handle dismissal (enableDrag=$enableDrag)',
      (tester) async {
        final results = await _open(
          tester,
          enableDrag: enableDrag,
          barrierDismissible: false,
        );
        expect(find.bySemanticsLabel('Close'), findsNothing);
        final before = tester.getRect(panel);
        await tester.tapAt(const Offset(8, 8));
        await tester.pumpAndSettle();
        expect(results, isEmpty);
        await tester.dragFrom(
          before.topCenter + const Offset(0, 8),
          const Offset(0, 190),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(panel), before);
        expect(results, isEmpty);
        await tester.dragFrom(
          before.topCenter - const Offset(0, 6),
          const Offset(0, 190),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(panel), before);
        expect(results, isEmpty);
      },
    );
  }

  testWidgets(
    'an inner list scrolls and overscrolls independently of the outer sheet',
    (tester) async {
      final inner = ScrollController();
      final outer = ScrollController();
      addTearDown(inner.dispose);
      addTearDown(outer.dispose);
      await _open(
        tester,
        builder: (_) => SizedBox(
          key: _panel,
          height: 320,
          child: ListView(
            controller: outer,
            children: [
              SizedBox(
                height: 180,
                child: ListView(
                  controller: inner,
                  physics: const ClampingScrollPhysics(),
                  children: const [SizedBox(height: 800)],
                ),
              ),
              const SizedBox(height: 500),
            ],
          ),
        ),
      );
      final before = tester.getRect(panel);
      final point = before.topCenter + const Offset(0, 100);
      await tester.dragFrom(point, const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(inner.offset, greaterThan(0));
      expect(outer.offset, 0);
      final gesture = await tester.startGesture(point);
      await gesture.moveBy(const Offset(0, 20));
      await gesture.moveBy(const Offset(0, 240));
      await tester.pump();
      expect(inner.offset, 0);
      expect(tester.getRect(panel), before);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(panel), before);
    },
  );

  for (final physics in [
    const ClampingScrollPhysics(),
    const BouncingScrollPhysics(),
  ]) {
    testWidgets(
      '$physics scrolls to top then hands the same drag to the sheet',
      (tester) async {
        final controller = ScrollController(initialScrollOffset: 110);
        addTearDown(controller.dispose);
        final results = await _open(
          tester,
          builder: (_) => SizedBox(
            key: _panel,
            height: 300,
            child: ListView(
              controller: controller,
              physics: physics,
              children: const [SizedBox(height: 1300)],
            ),
          ),
        );
        final before = tester.getRect(panel);
        final gesture = await tester.startGesture(
          before.topCenter + const Offset(0, 25),
        );
        await gesture.moveBy(const Offset(0, 20));
        await gesture.moveBy(const Offset(0, 60));
        await tester.pump();
        expect(controller.offset, inExclusiveRange(0, 110));
        expect(tester.getRect(panel), before);
        await gesture.moveBy(const Offset(0, 100));
        await tester.pump();
        expect(controller.offset, 0);
        expect(tester.getTopLeft(panel).dy, greaterThan(before.top));
        await gesture.moveBy(const Offset(0, -150));
        await tester.pump();
        expect(tester.getRect(panel), before);
        expect(controller.offset, greaterThan(0));
        await gesture.moveBy(const Offset(0, 320));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(results, [null]);
      },
    );
  }

  testWidgets('a veto that opens a confirmation restores the panel after it', (
    tester,
  ) async {
    late BuildContext sheetContext;
    await _open(
      tester,
      builder: (context) {
        sheetContext = context;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (_, _) => MSheet.show<void>(
            sheetContext,
            width: 320,
            builder: (_) => const SizedBox(height: 80, child: Text('confirm')),
          ),
          child: _content,
        );
      },
    );
    final resting = tester.getRect(panel);
    for (var i = 0; i < 2; i++) {
      await tester.dragFrom(
        resting.topCenter - const Offset(0, 24),
        Offset(0, resting.height),
      );
      await tester.pumpAndSettle();
      expect(find.text('confirm'), findsOneWidget);
      Navigator.of(tester.element(find.text('confirm'))).pop();
      await tester.pumpAndSettle();
      expect(tester.getRect(panel), resting);
    }
  });
}
