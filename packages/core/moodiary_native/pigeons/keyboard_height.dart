import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/keyboard_height.g.dart',
    dartPackageName: 'moodiary_native',
    kotlinOut:
        'android/src/main/kotlin/cn/yooss/moodiary_native/KeyboardHeight.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'cn.yooss.moodiary_native',
      includeErrorClass: false,
    ),
    swiftOut:
        'darwin/moodiary_native/Sources/moodiary_native/KeyboardHeight.g.swift',
    swiftOptions: SwiftOptions(includeErrorClass: false),
  ),
)
@EventChannelApi()
abstract class KeyboardHeightEvents {
  // Final docked keyboard height in logical pixels, sent as it starts moving.
  // Android includes the nav bar, like Flutter's viewInsets.
  double keyboardHeight();
}
