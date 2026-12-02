import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

class _Splashes extends InteractiveInkFeatureFactory {
  final hosts = <MaterialInkController>[];

  @override
  InteractiveInkFeature create({
    required MaterialInkController controller,
    required RenderBox referenceBox,
    required Offset position,
    required Color color,
    required TextDirection textDirection,
    bool containedInkWell = false,
    RectCallback? rectCallback,
    BorderRadius? borderRadius,
    ShapeBorder? customBorder,
    double? radius,
    VoidCallback? onRemoved,
  }) {
    hosts.add(controller);
    return InkSplash.splashFactory.create(
      controller: controller,
      referenceBox: referenceBox,
      position: position,
      color: color,
      textDirection: textDirection,
      containedInkWell: containedInkWell,
      rectCallback: rectCallback,
      borderRadius: borderRadius,
      customBorder: customBorder,
      radius: radius,
      onRemoved: onRemoved,
    );
  }
}

void main() {
  for (final (density, radius) in [
    (const MuiDensity.touch(), 16.0),
    (const MuiDensity.pointer(), 8.0),
  ]) {
    testWidgets('surface radius $radius and descendant ink', (tester) async {
      final splashes = _Splashes();
      final theme = buildMuiTheme(
        brightness: .light,
        density: density,
      ).copyWith(splashFactory: splashes);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Center(
            child: MSurface.outlined(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(title: const Text('tile'), onTap: () => taps++),
                  InkWell(onTap: () => taps++, child: const Text('ink')),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.byType(MInkWell), findsNothing);
      final surface = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(MSurface),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(surface.color, theme.colorScheme.surfaceContainerLow);
      expect(surface.surfaceTintColor, Colors.transparent);
      expect(surface.elevation, 0);
      expect(surface.clipBehavior, Clip.antiAlias);
      final shape = surface.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(radius));
      expect(shape.side.color, theme.colorScheme.outlineVariant);
      final host = Material.of(tester.element(find.text('ink')));
      for (final text in ['tile', 'ink']) {
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }
      expect(taps, 2);
      expect(splashes.hosts, [host, host]);
    });
  }
  testWidgets('action surface owns tap and long press', (tester) async {
    var taps = 0;
    var holds = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: MSurface.floating(
            onTap: () => taps++,
            onLongPress: () => holds++,
            child: const Text('action'),
          ),
        ),
      ),
    );
    expect(find.byType(MInkWell), findsOneWidget);
    await tester.tap(find.text('action'));
    await tester.longPress(find.text('action'));
    expect((taps, holds), (1, 1));
    await tester.pumpAndSettle();
  });
}
