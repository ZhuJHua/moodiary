import 'package:mui/mui.dart';

class DesktopDiaryScope extends InheritedWidget {
  const DesktopDiaryScope({
    super.key,
    required this.open,
    required super.child,
  });
  final ValueChanged<String> open;
  @override
  bool updateShouldNotify(DesktopDiaryScope oldWidget) =>
      open != oldWidget.open;
}
