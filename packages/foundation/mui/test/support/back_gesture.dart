import 'package:flutter/services.dart' show MethodCall, SystemChannels;
import 'package:flutter_test/flutter_test.dart';

Future<void> sendBackGesture(
  WidgetTester tester,
  String method, {
  double progress = 0,
  double touchY = 300,
}) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.backGesture.name,
    SystemChannels.backGesture.codec.encodeMethodCall(
      MethodCall(method, {
        'touchOffset': [0.0, touchY],
        'progress': progress,
        'swipeEdge': 0,
      }),
    ),
    (_) {},
  );
  await tester.pump();
}
