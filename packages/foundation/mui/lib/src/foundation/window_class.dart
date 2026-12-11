import 'package:flutter/widgets.dart';

enum MWindowClass {
  compact,
  medium,
  expanded,
  large,
  xlarge;

  static MWindowClass fromWidth(double width) => switch (width) {
    < 600 => compact,
    < 840 => medium,
    < 1200 => expanded,
    < 1600 => large,
    _ => xlarge,
  };

  bool isAtLeast(MWindowClass other) => index >= other.index;

  static MWindowClass of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_WindowClassValue>()?.value ??
      fromWidth(MediaQuery.sizeOf(context).width);
}

class MWindowClassScope extends StatelessWidget {
  const MWindowClassScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _WindowClassValue(
    value: MWindowClass.fromWidth(MediaQuery.sizeOf(context).width),
    child: child,
  );
}

class _WindowClassValue extends InheritedWidget {
  const _WindowClassValue({required this.value, required super.child});

  final MWindowClass value;

  @override
  bool updateShouldNotify(_WindowClassValue oldWidget) =>
      value != oldWidget.value;
}
