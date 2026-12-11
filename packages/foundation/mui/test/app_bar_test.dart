import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _title = Text('Page title');
const _body = SizedBox.expand(key: ValueKey('body'));

Widget _app(
  Widget home, {
  MuiDensity density = const MuiDensity.touch(),
  Brightness brightness = Brightness.light,
  double scale = 1,
  EdgeInsets padding = const EdgeInsets.only(top: 24),
}) => MuiTestApp(
  brightness: brightness,
  density: density,
  padding: padding,
  textScaler: TextScaler.linear(scale),
  home: home,
);

void main() {
  testWidgets('icon buttons use the text color at the large icon size', (
    tester,
  ) async {
    for (final density in const [MuiDensity.touch(), MuiDensity.pointer()]) {
      await tester.pumpWidget(
        _app(
          MScaffold(
            body: const SizedBox.expand(),
            appBar: MAppBar(
              title: _title,
              actions: [
                MIconButton(
                  icon: const Icon(LucideIcons.plus, key: ValueKey('action')),
                  onPressed: () {},
                ),
              ],
            ),
          ),
          density: density,
        ),
      );
      final context = tester.element(find.byKey(const ValueKey('action')));
      final icon = IconTheme.of(context);
      expect(icon.color, context.theme.colors.text);
      expect(icon.size, density.iconLg);
    }
  });

  testWidgets('crowded actions stay tappable against the safe trailing edge', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var tapped = -1;
    final actions = List.generate(
      5,
      (index) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => tapped = index,
        child: const SizedBox.square(dimension: 48),
      ),
    );
    await tester.pumpWidget(
      _app(
        MScaffold(
          body: const SizedBox.expand(),
          appBar: MAppBar(
            leading: GestureDetector(
              onTap: () => tapped = -2,
              child: const SizedBox.expand(),
            ),
            leadingWidth: 144,
            title: _title,
            actions: actions,
          ),
        ),
        padding: const EdgeInsets.only(right: 12),
      ),
    );
    final last = find.byWidget(actions.last);
    expect(tester.getRect(last).right, 360 - 12 - 4);
    await tester.tap(last);
    expect(tapped, 4);
    await tester.tapAt(tester.getCenter(find.byWidget(actions.first)));
    expect(tapped, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('root toolbar works without localization delegates', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(),
          child: Column(children: [MAppBar(title: _title)]),
        ),
      ),
    );
    expect(find.byWidget(_title), findsOneWidget);
    expect(find.byType(MIconButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (density, height) in [
    (const MuiDensity.touch(), 56.0),
    (const MuiDensity.pointer(), 48.0),
  ]) {
    for (final (name, host) in <(String, Widget Function(MAppBar))>[
      (
        'Column',
        (bar) => Column(
          children: [
            bar,
            const Expanded(child: _body),
          ],
        ),
      ),
      ('MScaffold', (bar) => MScaffold(appBar: bar, body: _body)),
    ]) {
      testWidgets('${density.mode} horizontal safe area in $name', (
        tester,
      ) async {
        const leading = SizedBox.expand(key: ValueKey('leading'));
        const action = SizedBox(width: 40, height: 40);
        const bar = MAppBar(leading: leading, actions: [action]);
        await tester.pumpWidget(
          _app(
            host(bar),
            density: density,
            padding: const EdgeInsets.fromLTRB(31, 24, 47, 12),
          ),
        );

        expect(
          tester.getRect(find.byWidget(bar)),
          Rect.fromLTWH(0, 0, 800, height + 24),
        );
        expect(tester.getTopLeft(find.byWidget(leading)), const Offset(35, 24));
        expect(tester.getTopRight(find.byWidget(action)).dx, 749);
        expect(tester.getTopLeft(find.byWidget(_body)).dy, height + 24);
      });
    }
    for (final scaffold in [true, false]) {
      testWidgets(
        '${density.mode} toolbar and inset in ${scaffold ? 'Scaffold' : 'Column'}',
        (tester) async {
          const bar = MAppBar(title: _title);
          final host = scaffold
              ? const MScaffold(appBar: bar, body: _body)
              : const Column(
                  children: [
                    bar,
                    Expanded(child: _body),
                  ],
                );
          await tester.pumpWidget(_app(host, density: density));
          final finder = find.byType(MAppBar);
          expect(bar.preferredSize.height, 56);
          expect(MAppBar.toolbarHeightOf(tester.element(finder)), height);
          expect(tester.getSize(finder).height, height + 24);
          expect(tester.getTopLeft(find.byWidget(_body)).dy, height + 24);
          expect(tester.getTopLeft(find.byWidget(_title)).dx, 16);
          expect(find.byType(MIconButton), findsNothing);
        },
      );
    }
    testWidgets('${density.mode} title spacing and leading width', (
      tester,
    ) async {
      const leading = ColoredBox(
        color: MColors.black,
        child: SizedBox.expand(),
      );
      for (final (width, spacing) in <(double?, double?)>[
        (null, null),
        (52, 0),
        (144, 12),
      ]) {
        await tester.pumpWidget(
          _app(
            MScaffold(
              body: const SizedBox.expand(),
              appBar: MAppBar(
                leading: leading,
                leadingWidth: width,
                titleSpacing: spacing,
                title: _title,
              ),
            ),
            density: density,
          ),
        );
        final slot = tester.getRect(find.byWidget(leading));
        expect(slot.left, 4);
        expect(slot.width, width ?? density.hitTarget + 8);
        expect(
          tester.getTopLeft(find.byWidget(_title)).dx,
          slot.right + (spacing ?? 4),
        );
      }
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('$brightness overlay covers status bar with extended body', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const MScaffold(
            extendBodyBehindAppBar: true,
            appBar: MAppBar(title: _title),
            body: _body,
          ),
          brightness: brightness,
        ),
      );
      final region = find.descendant(
        of: find.byType(MAppBar),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      );
      expect(tester.getRect(region).top, 0);
      expect(tester.getRect(region).height, 80);
      expect(
        tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value,
        systemOverlayStyleOf(brightness),
      );
      expect(tester.getTopLeft(find.byWidget(_body)).dy, 0);
    });
  }

  for (final (dialog, canPop, imply) in [
    (false, true, true),
    (true, true, true),
    (false, false, true),
    (false, true, false),
  ]) {
    testWidgets('pushed route dialog=$dialog canPop=$canPop imply=$imply', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const MScaffold(
            body: SizedBox.expand(),
            appBar: MAppBar(title: _title),
          ),
        ),
      );
      final navigator = Navigator.of(tester.element(find.byWidget(_title)));
      navigator.push<void>(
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
        return;
      }
      final label = dialog ? 'Close' : 'Back';
      expect(
        find.byIcon(dialog ? LucideIcons.x : LucideIcons.arrowLeft),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(label), findsOneWidget);
      final back = find.semantics.byLabel(label);
      expect(
        back.evaluate().single,
        isSemantics(
          label: label,
          tooltip: '',
          isButton: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('Detail'), canPop ? findsNothing : findsOneWidget);
    }, variant: TargetPlatformVariant.all());
  }

  for (final platform in TargetPlatform.values) {
    testWidgets('$platform title semantics', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await tester.pumpWidget(
        _app(
          const MScaffold(
            body: SizedBox.expand(),
            appBar: MAppBar(title: _title),
          ),
        ),
      );
      final flags = tester.getSemantics(find.byWidget(_title)).flagsCollection;
      expect(flags.isHeader, isTrue);
      expect(
        flags.namesRoute,
        platform != TargetPlatform.iOS && platform != TargetPlatform.macOS,
      );
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('large titles fit and a search field stays editable', (
    tester,
  ) async {
    for (final title in [
      Text('Long title ' * 40),
      const MField(contentPadding: EdgeInsets.symmetric(vertical: 4)),
    ]) {
      await tester.pumpWidget(
        _app(
          MScaffold(
            body: const SizedBox.expand(),
            appBar: MAppBar(title: title),
          ),
          density: const MuiDensity.pointer(),
          scale: 2,
        ),
      );
      final target = find.byWidget(title);
      expect(
        MediaQuery.textScalerOf(tester.element(target)).scale(10),
        closeTo(13.4, .001),
      );
      expect(tester.getRect(target).top, greaterThanOrEqualTo(24));
      expect(tester.getRect(target).bottom, lessThanOrEqualTo(72));
      if (title is MField) {
        await tester.enterText(target, 'query');
        expect(find.text('query'), findsOneWidget);
      } else {
        final context = tester.element(target);
        final style = DefaultTextStyle.of(context);
        expect(style.style, context.theme.typography.titleLarge.text);
        expect(style.maxLines, 1);
        expect(style.overflow, TextOverflow.ellipsis);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('RTL back button mirrors arrow icon while dialog keeps close X', (
    tester,
  ) async {
    for (final dialog in [false, true]) {
      await tester.pumpWidget(
        MuiTestApp(
          key: ValueKey(dialog),
          builder: (_, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: const MScaffold(
            body: SizedBox.expand(),
            appBar: MAppBar(title: _title),
          ),
        ),
      );
      Navigator.of(tester.element(find.byWidget(_title))).push<void>(
        MPageRoute(
          fullscreenDialog: dialog,
          builder: (_) => const MScaffold(
            body: SizedBox.expand(),
            appBar: MAppBar(title: Text('Detail')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byIcon(dialog ? LucideIcons.x : LucideIcons.arrowRight),
        findsOneWidget,
      );
      if (!dialog) {
        expect(find.byIcon(LucideIcons.arrowLeft), findsNothing);
      }
    }
  });
}
