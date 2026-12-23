import 'package:pigeon/pigeon.dart';

// A specialUse foreground service; the service logic stays in Dart.
@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/background_keep_alive.g.dart',
    dartPackageName: 'moodiary_native',
    kotlinOut: 'android/src/main/kotlin/cn/yooss/moodiary_native/BackgroundKeepAlive.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'cn.yooss.moodiary_native',
      includeErrorClass: false,
    ),
  ),
)
@HostApi()
abstract class BackgroundKeepAliveApi {
  bool isExempt();

  void requestExemption();

  // Notification text comes from Dart l10n.
  void setKeepAlive(
    bool enabled,
    String notificationText,
    String stopLabel,
    String channelName,
  );

  // This app's details page in system settings.
  void openAppSettings();
}

@FlutterApi()
abstract class BackgroundKeepAliveEvents {
  @async
  void onStopRequested();
}
