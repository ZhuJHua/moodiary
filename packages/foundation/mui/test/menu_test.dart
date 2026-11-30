import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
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
                    label: 'Search',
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
        final plainRow = find
            .ancestor(
              of: find.text('Search all documents'),
              matching: find.byType(Row),
            )
            .first;
        expect(tester.widget<Row>(plainRow).children, hasLength(1));
        await tester.tap(find.text('Search'));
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
