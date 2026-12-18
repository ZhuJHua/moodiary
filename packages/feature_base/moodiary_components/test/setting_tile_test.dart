import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('secret can be revealed, cleared and saved only when opted in', (
    tester,
  ) async {
    final values = <String>[];
    for (final allowEmpty in [false, true]) {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: Center(
            child: SettingInputTile(
              title: 'Key',
              value: 'secret',
              obscureText: true,
              allowEmpty: allowEmpty,
              helperText: 'Key help',
              onValue: values.add,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Key'));
      await tester.pumpAndSettle();
      expect(find.text('Key help'), findsOneWidget);
      final editor = find.byType(EditableText);
      expect(tester.widget<EditableText>(editor).obscureText, isTrue);
      await tester.tap(find.byIcon(LucideIcons.eyeOff));
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(editor).obscureText, isFalse);
      if (allowEmpty) {
        await tester.tap(
          find.descendant(
            of: find.byType(MField),
            matching: find.byIcon(LucideIcons.x),
          ),
        );
      } else {
        await tester.enterText(editor, '');
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(values, allowEmpty ? [''] : isEmpty);
    }
  });
}
