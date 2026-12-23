import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/app/window/window_events.g.dart',
    dartPackageName: 'moodiary_desktop',
    swiftOut: 'macos/Runner/WindowEvents.g.swift',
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

  List<WindowWorkArea> workAreas();
  void setAppearance(bool dark);
  void exitAnswered();
}

class WindowWorkArea {
  WindowWorkArea(this.left, this.top, this.width, this.height);

  double left;
  double top;
  double width;
  double height;
}
