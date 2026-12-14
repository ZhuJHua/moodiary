import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MChip', () {
    testWidgets('handles tap, selected semantics, and disabled state', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        var taps = 0;

        await tester.pumpWidget(
          MuiTestApp(
            home: Center(
              child: MChip(label: 'Travel', onTap: () => taps++),
            ),
          ),
        );
        await tester.tap(find.byType(MChip));
        expect(taps, 1);

        await tester.pumpWidget(
          MuiTestApp(
            home: Center(
              child: MChip(
                label: 'Travel',
                selected: true,
                onTap: () => taps++,
              ),
            ),
          ),
        );
        expect(
          tester.getSemantics(find.byType(MChip)),
          isSemantics(isSelected: true, hasSelectedState: true),
        );

        await tester.pumpWidget(
          const MuiTestApp(
            home: Center(child: MChip(label: 'Travel')),
          ),
        );
        expect(
          find.semantics.byLabel('Travel').evaluate().single,
          isSemantics(
            hasEnabledState: true,
            isEnabled: false,
            hasTapAction: false,
          ),
        );
        await tester.tap(find.byType(MChip));
        expect(taps, 1);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
      'keeps label tap and remove target independent across LTR and RTL',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          for (final direction in TextDirection.values) {
            var taps = 0;
            var removals = 0;
            await tester.pumpWidget(
              MuiTestApp(
                density: const MuiDensity.touch(),
                home: Directionality(
                  textDirection: direction,
                  child: Center(
                    child: MChip(
                      label: 'A',
                      semanticLabel: 'Tag A',
                      leading: const Icon(LucideIcons.bookOpen, size: 18),
                      selected: true,
                      onTap: () => taps++,
                      onRemove: () => removals++,
                      removeTooltip: 'Remove Tag A',
                    ),
                  ),
                ),
              ),
            );
            expect(
              find.semantics.byLabel('Tag A').evaluate().single,
              isSemantics(
                isButton: true,
                isSelected: true,
                isEnabled: true,
                hasTapAction: true,
              ),
            );
            expect(
              find.semantics.byLabel('Remove Tag A').evaluate().single,
              isSemantics(isButton: true, hasTapAction: true),
            );
            await tester.tap(find.text('A'));
            expect((taps, removals), (1, 0));
            await tester.tap(find.byIcon(LucideIcons.x));
            expect((taps, removals), (1, 1));
            await tester.pumpAndSettle();
          }

          var removals = 0;
          await tester.pumpWidget(
            MuiTestApp(
              home: Center(
                child: MChip(label: 'Travel', onRemove: () => removals++),
              ),
            ),
          );
          expect(find.semantics.byLabel('Delete'), findsOneWidget);
          await tester.tap(find.byIcon(LucideIcons.x));
          expect(removals, 1);
        } finally {
          semantics.dispose();
        }
      },
    );
  });

  group('MChipBar', () {
    testWidgets('selects tapped chip and pages via wheel and chevrons', (
      tester,
    ) async {
      int? picked;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: MScaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 240,
                child: MChipBar<int>(
                  items: List.generate(
                    10,
                    (i) => MChipData(value: i, label: 'Item $i'),
                  ),
                  selected: 0,
                  onSelected: (value) => picked = value,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Item 1'));
      expect(picked, 1);

      final left = find.byIcon(LucideIcons.chevronLeft);
      final right = find.byIcon(LucideIcons.chevronRight);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      expect(left, findsNothing);
      expect(right, findsOneWidget);

      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(find.byType(ListView)),
          scrollDelta: const Offset(0, 50),
        ),
      );
      await tester.pumpAndSettle();
      expect(position.pixels, 50);
      expect(left, findsOneWidget);

      await tester.tap(right);
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(50));

      for (var page = 0; page < 12 && right.evaluate().isNotEmpty; page++) {
        await tester.tap(right);
        await tester.pumpAndSettle();
      }
      expect(right, findsNothing);
    });
  });
}
