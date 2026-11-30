import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  for (final (left, top, expected) in [
    (264.0, 180.0, const Rect.fromLTWH(220, 226, 168, 56)),
    (32.0, 760.0, const Rect.fromLTWH(32, 698, 168, 56)),
  ]) {
    testWidgets('touch menu placement for anchor at ($left, $top)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildMuiTheme(
            brightness: .light,
            density: const MuiDensity.touch(),
          ),
          home: Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                width: 80,
                height: 40,
                child: MMenuButton<int>(
                  entries: const [MMenuEntry(value: 1, label: 'One')],
                  onSelected: (_) {},
                  child: const Text('Menu'),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      final surface = find.byWidgetPredicate(
        (widget) => widget is Material && widget.type == MaterialType.card,
      );
      expect(tester.getRect(surface), expected);
    });
  }

  for (final pointer in [true, false]) {
    testWidgets(
      'menu shortcut with pointer=$pointer',
      (tester) async {
        int? selected;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildMuiTheme(
              brightness: Brightness.light,
              density: pointer
                  ? const MuiDensity.pointer()
                  : const MuiDensity.touch(),
            ),
            home: Center(
              child: MMenuButton<int>(
                entries: [
                  MMenuEntry(
                    value: 1,
                    label: 'Search all documents across every collection and folder',
                    shortcut: MKeys.primary(LogicalKeyboardKey.keyK),
                  ),
                  const MMenuEntry(value: 2, label: 'Search all documents'),
                ],
                onSelected: (value) => selected = value,
                child: const Text('Menu'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        final shortcut = find.text(
          defaultTargetPlatform == TargetPlatform.macOS ? '⌘K' : 'Ctrl+K',
        );
        final row = find
            .ancestor(of: shortcut, matching: find.byType(Row))
            .first;
        expect(tester.getTopRight(shortcut).dx, tester.getTopRight(row).dx);
        final label = find.text(
          'Search all documents across every collection and folder',
        );
        expect(tester.getSize(row).width, greaterThan(260));
        expect(
          tester.getTopLeft(shortcut).dx - tester.getTopRight(label).dx,
          closeTo(12, 0.01),
        );
        final plainRow = find
            .ancestor(
              of: find.text('Search all documents'),
              matching: find.byType(Row),
            )
            .first;
        expect(tester.widget<Row>(plainRow).children, hasLength(1));
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(selected, 1);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );
  }
}
