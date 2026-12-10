import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';

import 'support/pump.dart';

void main() {
  testWidgets('selected metadata title and subtitle use the soft accent ink', (
    tester,
  ) async {
    await tester.pumpWidget(
      muiTestApp(
        MetaTile<String>(
          selected: true,
          leading: const Icon(LucideIcons.hash),
          title: 'Title',
          subtitle: 'Subtitle',
          onTap: () {},
          entries: const [],
          onSelected: (_) {},
        ),
      ),
    );
    final colors = tester.element(find.text('Title')).theme.colors;
    for (final label in ['Title', 'Subtitle']) {
      expect(
        tester.widget<Text>(find.text(label)).style!.color,
        colors.onAccentSoft,
      );
    }
  });
}
