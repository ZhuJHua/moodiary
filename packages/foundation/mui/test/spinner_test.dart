import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

const _iconColor = Color(0xff123456);

Widget _host(
  Widget spinner, {
  bool reduced = false,
  bool enabled = true,
  MuiDensity density = const MuiDensity.touch(),
}) => MaterialApp(
  theme: buildMuiTheme(brightness: .light, density: density),
  localizationsDelegates: const [GlobalMuiLocalizations.delegate],
  home: MediaQuery(
    data: MediaQueryData(
      disableAnimations: reduced,
      textScaler: const TextScaler.linear(2),
    ),
    child: TickerMode(
      enabled: enabled,
      child: IconTheme(
        data: const IconThemeData(color: _iconColor),
        child: Center(child: spinner),
      ),
    ),
  ),
);

void main() {
  final paint = find.descendant(
    of: find.byType(MSpinner),
    matching: find.byType(CustomPaint),
  );
  for (final density in [
    const MuiDensity.touch(),
    const MuiDensity.pointer(),
  ]) {
    testWidgets(
      '${density.mode} spinner preserves custom sizes and paints the nearest round stroke in IconTheme color',
      (tester) async {
        for (final (size, stroke) in [
          (11.0, 1.5),
          (MSpinner.xs, 1.5),
          (MSpinner.sm, 2.0),
          (18.0, 2.0),
          (MSpinner.md, 2.0),
          (MSpinner.lg, 3.0),
          (MSpinner.xl, 3.5),
        ]) {
          await tester.pumpWidget(
            _host(MSpinner(size: size), reduced: true, density: density),
          );
          expect(tester.getSize(paint), Size.square(size));
          expect(
            paint,
            paints..arc(
              sweepAngle: 1.5 * math.pi,
              strokeCap: StrokeCap.round,
              strokeWidth: stroke,
              color: _iconColor,
            ),
          );
        }
        await tester.pumpWidget(
          _host(
            const MSpinner(
              color: Color(0xffabcdef),
              strokeWidth: 4,
              semanticLabel: '',
            ),
            reduced: true,
          ),
        );
        expect(
          paint,
          paints..arc(color: const Color(0xffabcdef), strokeWidth: 4),
        );
        expect(find.bySemanticsLabel('Loading'), findsNothing);
      },
    );
  }

  testWidgets(
    'motion changes live, resumes after TickerMode and finishes once',
    (tester) async {
      await tester.pumpWidget(_host(const MSpinner()));
      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 275));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpWidget(_host(const MSpinner(), reduced: true));
      expect(paint, paints..arc(sweepAngle: 1.5 * math.pi));
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(_host(const MSpinner()));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpWidget(_host(const MSpinner(), enabled: false));
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(_host(const MSpinner()));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpWidget(_host(const MSpinner(done: true)));
      expect(find.bySemanticsLabel('Completed'), findsOneWidget);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 601));
      expect(
        paint,
        paints
          ..circle()
          ..path(),
      );
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(_host(const MSpinner(semanticLabel: 'Syncing')));
      expect(find.bySemanticsLabel('Syncing'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets(
    'page centers a large spinner and fades its label in immediately',
    (tester) async {
      await tester.pumpWidget(_host(const MSpinner.page(label: 'Syncing')));
      final opacity = find.descendant(
        of: find.byType(MSpinner),
        matching: find.byType(Opacity),
      );
      expect(tester.widget<Opacity>(opacity).opacity, 0);
      await tester.pump(const Duration(milliseconds: 75));
      expect(tester.widget<Opacity>(opacity).opacity, closeTo(.5, .01));
      await tester.pump(const Duration(milliseconds: 75));
      expect(tester.widget<Opacity>(opacity).opacity, 1);
      expect(tester.getSize(paint), const Size.square(MSpinner.lg));
      expect(find.text('Syncing'), findsOneWidget);
      expect(find.bySemanticsLabel('Syncing'), findsOneWidget);
      await tester.pumpWidget(_host(const MSpinner.page(), reduced: true));
      expect(tester.getCenter(paint), tester.getCenter(find.byType(MSpinner)));
      expect(tester.binding.transientCallbackCount, 0);
    },
  );
}
