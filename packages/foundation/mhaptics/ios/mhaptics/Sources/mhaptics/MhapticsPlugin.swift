import Flutter

public class MhapticsPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    HapticsApiSetup.setUp(binaryMessenger: registrar.messenger(), api: Haptics())
  }
}
