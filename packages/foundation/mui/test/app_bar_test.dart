import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _title = Text('Page title');
const _body = SizedBox.expand(key: ValueKey('body'));

Widget _app(
  MAppBar appBar, {
  Key? key,
  MuiDensity density = const MuiDensity.touch(),
  Brightness brightness = Brightness.light,
  double scale = 1,
  EdgeInsets padding = const EdgeInsets.only(top: 24),
  TextDirection direction = TextDirection.ltr,
  bool extendBehind = false,
}) => MuiTestApp(
  key: key,
  brightness: brightness,
  density: density,
  padding: padding,
  textScaler: TextScaler.linear(scale),
  builder: (_, child) =>
      Directionality(textDirection: direction, child: child!),
  home: MScaffold(
    extendBodyBehindAppBar: extendBehind,
    appBar: appBar,
    body: _body,
  ),
);

void main() {
  group('layout and insets', () {
    testWidgets(
      'adapts toolbar height to density and respects safe-area insets',
      (tester) async {
        const leading = SizedBox.expand(key: ValueKey('leading'));
        const action = SizedBox(width: 40, height: 40);
        const bar = MAppBar(leading: leading, actions: [action]);

        for (final (density, height) in [
          (const MuiDensity.touch(), 56.0),
          (const MuiDensity.pointer(), 48.0),
        ]) {
          await tester.pumpWidget(
            _app(
              bar,
              density: density,
              padding: const EdgeInsets.fromLTRB(31, 24, 47, 12),
            ),
          );
          expect(
            MAppBar.toolbarHeightOf(tester.element(find.byWidget(bar))),
            height,
          );
          expect(
            tester.getRect(find.byWidget(bar)),
            Rect.fromLTWH(0, 0, 800, height + 24),
          );
          expect(
            tester.getTopLeft(find.byWidget(leading)),
            const Offset(35, 24),
          );
          expect(tester.getTopRight(find.byWidget(action)).dx, 749);
          expect(tester.getTopLeft(find.byWidget(_body)).dy, height + 24);
        }
      },
    );

    testWidgets(
      'respects leadingWidth, titleSpacing, and keeps crowded actions tappable',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var tapped = -1;
        const leading = SizedBox.expand(key: ValueKey('leading'));
        final actions = List.generate(
          5,
          (i) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => tapped = i,
            child: const SizedBox.square(dimension: 48),
          ),
        );
        await tester.pumpWidget(
          _app(
            MAppBar(
              leading: leading,
              leadingWidth: 96,
              titleSpacing: 12,
              title: _title,
              actions: actions,
            ),
            padding: const EdgeInsets.only(right: 12),
          ),
        );
        final slot = tester.getRect(find.byWidget(leading));
        expect(slot.width, 96);
        expect(tester.getTopLeft(find.byWidget(_title)).dx, slot.right + 12);
        await tester.tap(find.byWidget(actions.last));
        expect(tapped, 4);
        await tester.tapAt(tester.getCenter(find.byWidget(actions.first)));
        expect(tapped, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('handles long titles and interactive search fields cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          MAppBar(title: Text('Long title ' * 40)),
          density: const .pointer(),
          scale: 2,
        ),
      );
      expect(tester.takeException(), isNull);

      const field = MField(contentPadding: EdgeInsets.symmetric(vertical: 4));
      await tester.pumpWidget(
        _app(const MAppBar(title: field), density: const .pointer(), scale: 2),
      );
      await tester.enterText(find.byWidget(field), 'query');
      expect(find.text('query'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('navigation and overlay', () {
    testWidgets(
      'implies back/close button on pushed routes, PopScope, and RTL',
      (tester) async {
        for (final (dialog, canPop, imply, dir) in [
          (false, true, true, TextDirection.ltr),
          (false, false, true, TextDirection.ltr),
          (true, true, true, TextDirection.ltr),
          (false, true, false, TextDirection.ltr),
          (false, true, true, TextDirection.rtl),
          (true, true, true, TextDirection.rtl),
        ]) {
          await tester.pumpWidget(
            _app(
              const MAppBar(title: _title),
              key: ValueKey((dialog, canPop, imply, dir)),
              direction: dir,
            ),
          );
          Navigator.of(tester.element(find.byWidget(_title))).push<void>(
            MPageRoute(
              fullscreenDialog: dialog,
              builder: (_) => PopScope(
                canPop: canPop,
                child: MScaffold(
                  body: const SizedBox.expand(),
                  appBar: MAppBar(
                    automaticallyImplyLeading: imply,
                    title: const Text('Detail'),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          if (!imply) {
            expect(find.byType(MIconButton), findsNothing);
            continue;
          }
          final icon = dialog
              ? LucideIcons.x
              : dir == TextDirection.rtl
              ? LucideIcons.arrowRight
              : LucideIcons.arrowLeft;
          expect(find.byIcon(icon), findsOneWidget);
          await tester.tap(find.byIcon(icon));
          await tester.pumpAndSettle();
          expect(find.text('Detail'), canPop ? findsNothing : findsOneWidget);
        }
      },
    );

    testWidgets(
      'overlays body with system UI style when extendBodyBehindAppBar is true',
      (tester) async {
        await tester.pumpWidget(
          _app(
            const MAppBar(title: _title),
            brightness: .dark,
            extendBehind: true,
          ),
        );
        final region = find.descendant(
          of: find.byType(MAppBar),
          matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        );
        expect(
          tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value,
          systemOverlayStyleOf(Brightness.dark),
        );
        expect(tester.getTopLeft(find.byWidget(_body)).dy, 0);
      },
    );
  });
}
