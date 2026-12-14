import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('AnimatedText follows theme motion and reduced motion', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      await tester.pumpWidget(
        MuiTestApp(
          disableAnimations: reduced,
          home: const AnimatedText('', style: null),
        ),
      );
      final switcher = find.descendant(
        of: find.byType(AnimatedText),
        matching: find.byType(AnimatedSwitcher),
      );
      expect(
        tester.widget<AnimatedSwitcher>(switcher).duration,
        reduced ? Duration.zero : tester.element(switcher).theme.motion.medium,
      );
      expect(find.text('...'), findsOneWidget);
    }
  });

  test('removeLineBreaks replaces breaks with one space', () {
    expect('hello\r\n  world\n'.removeLineBreaks(), 'hello world ');
  });
}
