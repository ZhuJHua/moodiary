import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('centers a lone title and lays out optional content in order', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MuiTestApp(home: MEmptyState(title: 'No entries')),
    );
    final title = find.text('No entries');
    expect(tester.getCenter(title), tester.getCenter(find.byType(MEmptyState)));

    var tapped = false;
    await tester.pumpWidget(
      MuiTestApp(
        home: MEmptyState(
          title: 'No entries',
          icon: LucideIcons.bookOpen,
          description: 'Start a diary',
          action: MButton(label: 'Write', onPressed: () => tapped = true),
        ),
      ),
    );
    final icon = find.byIcon(LucideIcons.bookOpen);
    final detail = find.text('Start a diary');
    final button = find.byType(MButton);
    expect(tester.getRect(icon).bottom, lessThan(tester.getRect(title).top));
    expect(tester.getRect(title).bottom, lessThan(tester.getRect(detail).top));
    expect(tester.getRect(detail).bottom, lessThan(tester.getRect(button).top));
    await tester.tap(button);
    expect(tapped, isTrue);
  });
}
