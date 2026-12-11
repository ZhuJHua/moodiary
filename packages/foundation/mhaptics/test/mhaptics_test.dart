import 'package:flutter_test/flutter_test.dart';
import 'package:mhaptics/mhaptics.dart';

void main() {
  test('NativeHapticType defines all 12 semantic feedback types', () {
    expect(NativeHapticType.values, hasLength(12));
  });
}
