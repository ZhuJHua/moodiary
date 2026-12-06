import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _host(
  MProgressBar bar, {
  bool reduced = false,
  bool enabled = true,
  TextDirection direction = TextDirection.ltr,
}) => MuiTestApp(
  home: Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: TickerMode(
        enabled: enabled,
        child: Center(child: SizedBox(width: 200, child: bar)),
      ),
    ),
  ),
);

void main() {
  final bar = find.byType(MProgressBar);
  final fill = find.descendant(of: bar, matching: find.byType(DecoratedBox));
  for (final reduced in [false, true]) {
    testWidgets(
      'empty track under intrinsic dialog constraints (reduced motion: $reduced)',
      (tester) async {
        Widget dialog(double? value) => MuiTestApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Center(
              child: IntrinsicWidth(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 280),
                  child: MProgressBar(value: value),
                ),
              ),
            ),
          ),
        );
        void expectEmptyTrack() {
          expect(tester.takeException(), isNull);
          expect(fill, findsNothing);
          final track = tester.renderObject<RenderBox>(bar);
          expect(track.getMaxIntrinsicWidth(double.infinity).isFinite, isTrue);
          expect(track.size.width, greaterThan(0));
        }

        await tester.pumpWidget(dialog(0));
        expectEmptyTrack();
        await tester.pumpWidget(dialog(null));
        await tester.pump(const Duration(milliseconds: 400));
        expect(fill, findsOneWidget);
        await tester.pumpWidget(dialog(0));
        await tester.pumpAndSettle();
        expectEmptyTrack();
      },
    );
  }
  testWidgets(
    'heights, theme roles, radius overrides and percentage semantics',
    (tester) async {
      for (final (widget, height) in [
        (const MProgressBar.thin(value: .42), 2.0),
        (const MProgressBar(value: .42), 4.0),
        (const MProgressBar(value: .42, height: MProgressBar.thick), 8.0),
      ]) {
        await tester.pumpWidget(_host(widget));
        expect(tester.getSize(bar), Size(200, height));
        expect(tester.getSize(fill), Size(84, height));
        expect(tester.getSemantics(bar).value, '42%');
        final colors = tester.element(bar).theme.colors;
        final track = tester.widget<ColoredBox>(
          find.descendant(of: bar, matching: find.byType(ColoredBox)),
        );
        final decoration =
            tester.widget<DecoratedBox>(fill).decoration as BoxDecoration;
        expect(track.color, colors.surfaceContainerHighest);
        expect(decoration.color, colors.primary);
        expect(
          decoration.borderRadius,
          height == 2 ? BorderRadius.zero : BorderRadius.circular(height / 2),
        );
      }
      const custom = MProgressBar(
        value: .25,
        color: Color(0xff123456),
        trackColor: Color(0xff765432),
        borderRadius: BorderRadius.all(Radius.circular(1)),
      );
      await tester.pumpWidget(
        _host(custom, direction: TextDirection.rtl, reduced: true),
      );
      expect(tester.getRect(fill).right, tester.getRect(bar).right);
      expect(tester.getSize(fill).width, 50);
      final decoration =
          tester.widget<DecoratedBox>(fill).decoration as BoxDecoration;
      expect(decoration.color, custom.color);
      expect(decoration.borderRadius, custom.borderRadius);
      expect(
        tester
            .widget<ColoredBox>(
              find.descendant(of: bar, matching: find.byType(ColoredBox)),
            )
            .color,
        custom.trackColor,
      );
    },
  );

  testWidgets(
    'null to value to null preserves current geometry and interpolates for 250ms',
    (tester) async {
      await tester.pumpWidget(_host(const MProgressBar()));
      await tester.pump(const Duration(milliseconds: 800));
      final before = tester.getRect(fill);
      expect(before.width, closeTo(96, .001));
      await tester.pumpWidget(_host(const MProgressBar(value: .8)));
      expect(tester.getRect(fill), before);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      expect(tester.getRect(fill).width, closeTo(128, .001));
      await tester.pump(const Duration(milliseconds: 125));
      expect(tester.getRect(fill).width, 160);
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(_host(const MProgressBar(value: .3)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      expect(tester.getRect(fill).width, closeTo(110, .001));
      final interrupted = tester.getRect(fill);
      await tester.pumpWidget(_host(const MProgressBar()));
      expect(tester.getRect(fill), interrupted);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getRect(fill), isNot(interrupted));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets('indeterminate travel mirrors in RTL, stops and resumes live', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const MProgressBar()));
    await tester.pump(const Duration(milliseconds: 400));
    final left = tester.getRect(fill).left - tester.getRect(bar).left;
    await tester.pumpWidget(
      _host(const MProgressBar(), direction: TextDirection.rtl),
    );
    expect(
      tester.getRect(bar).right - tester.getRect(fill).right,
      closeTo(left, .001),
    );
    await tester.pumpWidget(_host(const MProgressBar(), reduced: true));
    expect(tester.getRect(fill).width, closeTo(96, .001));
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(_host(const MProgressBar()));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpWidget(_host(const MProgressBar(), enabled: false));
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(_host(const MProgressBar()));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
  });
}
