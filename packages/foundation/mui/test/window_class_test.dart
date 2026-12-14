import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  test('window class boundaries', () {
    for (final entry in <double, MWindowClass>{
      599.9: .compact,
      600: .medium,
      839.9: .medium,
      840: .expanded,
      1199.9: .expanded,
      1200: .large,
      1599.9: .large,
      1600: .xlarge,
    }.entries) {
      expect(MWindowClass.fromWidth(entry.key), entry.value);
    }
    expect(MWindowClass.large.isAtLeast(.medium), isTrue);
    expect(MWindowClass.large.isAtLeast(.xlarge), isFalse);
  });

  testWidgets('scope only rebuilds dependents across a breakpoint', (
    tester,
  ) async {
    final builds = <MWindowClass>[];
    final probe = Builder(
      builder: (context) {
        builds.add(MWindowClass.of(context));
        return const SizedBox();
      },
    );
    for (final width in [600.0, 839.9, 840.0, 1199.9]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: Size(width, 800)),
          child: MWindowClassScope(child: probe),
        ),
      );
    }
    expect(builds, [MWindowClass.medium, MWindowClass.expanded]);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(1600, 800)),
        child: probe,
      ),
    );
    expect(builds.last, MWindowClass.xlarge);
  });
}
