import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/haptics.g.dart',
    dartPackageName: 'mhaptics',
    kotlinOut: 'android/src/main/kotlin/cn/yooss/mhaptics/Haptics.g.kt',
    kotlinOptions: KotlinOptions(package: 'cn.yooss.mhaptics'),
    swiftOut: 'ios/mhaptics/Sources/mhaptics/Haptics.g.swift',
    swiftOptions: SwiftOptions(),
  ),
)
enum NativeHapticType {
  selection,
  tick,
  toggleOn,
  toggleOff,
  light,
  medium,
  heavy,
  soft,
  rigid,
  success,
  warning,
  error,
}

@HostApi()
abstract class HapticsApi {
  void trigger(NativeHapticType type);
}
