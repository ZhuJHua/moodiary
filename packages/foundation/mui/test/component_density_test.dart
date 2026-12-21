import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  for (final density in const [MuiDensity.pointer(), MuiDensity.touch()]) {
    final pointer = density.mode == .pointer;
    group(density.mode.name, () {
      testWidgets('setting headers, rows and separators', (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: CustomScrollView(
              slivers: [
                const MSliverSettingGroup(
                  first: true,
                  title: 'First',
                  trailing: Text('Edit'),
                  children: [
                    MListTile(title: 'Single'),
                    MListTile(title: 'Double', subtitle: 'Details'),
                  ],
                ),
                MSliverReorderableSettingGroup<String>(
                  title: 'Next',
                  items: const ['A', 'B'],
                  itemBuilder: (_, item, handle) => MListTile(title: item),
                  onReorder: (_, _) {},
                ),
              ],
            ),
          ),
        );
        final theme = tester.element(find.text('First')).theme;
        final type = theme.typography;
        TextStyle? style(String label) =>
            tester.widget<Text>(find.text(label)).style;
        Rect rect(String label) => tester.getRect(find.text(label));
        final inset = pointer ? 8.0 : 16.0;
        expect(
          style('First'),
          pointer ? type.titleMedium.emphasized.text : type.titleLarge.text,
        );
        expect(rect('First').topLeft, Offset(inset, pointer ? 0 : 16));
        expect(
          rect('Edit').right,
          tester.getSize(find.byType(MListHeader).first).width - inset,
        );
        expect(rect('Edit').center.dy, closeTo(rect('First').center.dy, 0.5));
        final tiles = find.byType(MListTile);
        final single = tester.getRect(tiles.first);
        final doubleRow = tester.getRect(tiles.at(1));
        expect(single.top - rect('First').bottom, pointer ? 6 : 8);
        expect(rect('Next').top - doubleRow.bottom, pointer ? 32 : 16);
        expect(single.height, 56);
        expect(doubleRow.height, pointer ? 64 : 72);
        expect(rect('Single').left, inset);
        expect(
          style('Single'),
          pointer ? type.bodyMedium.text : type.bodyLarge.text,
        );
        expect(
          style('Details'),
          pointer ? type.bodySmall.textMuted : type.bodyMedium.textMuted,
        );
        final dividers = find.byType(MListDivider);
        expect(tester.getTopLeft(dividers.first).dy, single.bottom);
        expect(
          tester.getTopLeft(dividers.at(1)).dy,
          tester.getBottomLeft(tiles.at(2)).dy,
        );
        if (pointer) expect(dividers, findsNWidgets(2));
        final line = tester.widget<ColoredBox>(
          find.descendant(
            of: dividers.first,
            matching: find.byType(ColoredBox),
          ),
        );
        final colors = theme.colors;
        expect(
          line.color,
          pointer
              ? Color.alphaBlend(colors.fill, colors.background)
              : colors.divider,
        );
      });

      testWidgets('box group aligns separators with leading icon rows', (
        tester,
      ) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: Center(
              child: Builder(
                builder: (context) => MListGroup(
                  showLeadingIcons: true,
                  dividerIndent: MListTile.leadingTextInsetOf(context),
                  children: [
                    if (pointer)
                      const MListHeader(title: 'Actions', first: true),
                    for (final title in ['One', 'Two'])
                      MListTile(
                        title: title,
                        leading: const Icon(LucideIcons.cloud),
                        trailing: const SizedBox(height: 48),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        final divider = tester.widget<MDivider>(find.byType(MDivider));
        expect(
          divider.indent,
          pointer ? tester.getTopLeft(find.text('One')).dx : 16,
        );
        expect(divider.endIndent, pointer ? 8 : 16);
        expect(
          tester.getSize(find.byType(MListTile).first).height,
          pointer ? 72 : 64,
        );
      });

      testWidgets('selection marks, empty state and page typography', (
        tester,
      ) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: const Column(
              children: [
                MSelectMark(selected: true),
                MSelectMark(selected: true, size: 30),
                MEmptyState(icon: LucideIcons.cloud, title: 'Empty'),
              ],
            ),
          ),
        );
        final type = tester.element(find.text('Empty')).theme.typography;
        final marks = find.byType(MSelectMark);
        final size = pointer ? 18.0 : 22.0;
        expect(tester.getSize(marks.first), Size.square(size));
        expect(tester.getSize(marks.last), const Size.square(30));
        final checks = find.byIcon(LucideIcons.check);
        expect(tester.widget<Icon>(checks.first).size, size * 2 / 3);
        expect(tester.widget<Icon>(checks.last).size, 20);
        expect(
          tester.widget<Icon>(find.byIcon(LucideIcons.cloud)).size,
          pointer ? 32 : 48,
        );
        expect(
          tester.widget<Text>(find.text('Empty')).style,
          pointer ? type.titleMedium.emphasized.text : type.titleMedium.text,
        );
        expect(type.byLevel('titlePage'), same(type.titlePage));
        final page = type.titlePage.emphasized.text;
        expect(page.fontSize, 18);
        expect(page.height, 26 / 18);
        expect(page.fontWeight, FontWeight.w600);
      });
    });
  }
}
