import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/app/window/window_events.g.dart',
    dartPackageName: 'moodiary_desktop',
    swiftOut: 'macos/Runner/WindowEvents.g.swift',
    cppHeaderOut: 'windows/runner/window_events.g.h',
    cppSourceOut: 'windows/runner/window_events.g.cpp',
    cppOptions: CppOptions(namespace: 'moodiary'),
  ),
)
@FlutterApi()
abstract class WindowEvents {
  void sleep();
  @async
  void sessionEnding();
  void dragEntered(double x, double y, List<String> paths);
  void dragUpdated(double x, double y, List<String> paths);
  void dragExited();
  void filesDropped(double x, double y, List<String> paths);
}

@HostApi()
abstract class WindowHost {
  int handle();

  /// Move a staged file without replacement. False means the name is taken.
  bool publishExport(String staged, String destination);
}

@HostApi()
abstract class MacExportHost {
  String replacementDirectory(String destination);
}

@HostApi()
abstract class WindowsExportHost {
  void commitExport(String staged, String destination);
}
