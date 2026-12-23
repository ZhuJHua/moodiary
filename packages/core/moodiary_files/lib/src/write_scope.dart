import 'package:flutter/widgets.dart';

class WriteScope extends InheritedWidget {
  const WriteScope({super.key, required this.runWrite, required super.child});

  final Future<bool> Function(Future<void> Function() write) runWrite;

  /// Returns false if the window has already started exiting.
  static Future<bool> run(
    BuildContext context,
    Future<void> Function() write,
  ) async {
    final scope = context.getInheritedWidgetOfExactType<WriteScope>();
    if (scope != null) return scope.runWrite(write);
    await write();
    return true;
  }

  @override
  bool updateShouldNotify(WriteScope oldWidget) => false;
}
