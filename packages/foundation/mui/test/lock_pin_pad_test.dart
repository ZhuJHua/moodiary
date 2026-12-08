import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _host(Widget child, {MuiDensity density = const MuiDensity.pointer()}) =>
    MuiTestApp(
      density: density,
      home: MScaffold(
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    );

void main() {
  for (final density in const [MuiDensity.touch(), MuiDensity.pointer()]) {
    testWidgets(
      '${density.mode.name} PIN accepts main and keypad digits and backspace when autofocused',
      (tester) async {
        final pins = <String>[];
        await tester.pumpWidget(
          _host(
            LockPinPad(title: 'PIN', autofocus: true, onCompleted: pins.add),
            density: density,
          ),
        );
        await tester.pump();
        for (final key in [
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.numpad9,
          LogicalKeyboardKey.backspace,
          LogicalKeyboardKey.numpad0,
          LogicalKeyboardKey.digit3,
          LogicalKeyboardKey.numpad4,
        ]) {
          await tester.sendKeyEvent(key);
        }
        await tester.pump(kLockPinVerifyDelay);
        expect(pins, ['1034']);
      },
    );
  }

  testWidgets('PIN without autofocus does not steal focus from sibling input', (
    tester,
  ) async {
    final fieldFocus = FocusNode();
    addTearDown(fieldFocus.dispose);
    final pins = <String>[];
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            MField(focusNode: fieldFocus, autofocus: true),
            LockPinPad(title: 'PIN', onCompleted: pins.add),
          ],
        ),
        density: const MuiDensity.touch(),
      ),
    );
    await tester.pump();
    expect(fieldFocus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.pump(kLockPinVerifyDelay);
    expect(pins, isEmpty);
  });

  testWidgets('editing, clearing or rejecting cancels pending PIN submission', (
    tester,
  ) async {
    final pins = <String>[];
    final controller = LockPinPadController();
    await tester.pumpWidget(
      _host(
        LockPinPad(
          title: 'PIN',
          autofocus: true,
          controller: controller,
          onCompleted: pins.add,
        ),
      ),
    );
    await tester.pump();
    Future<void> enterPin() async {
      for (var index = 0; index < kPinLength; index++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      }
    }

    for (final cancel in [controller.clear, controller.reject]) {
      await enterPin();
      cancel();
      await tester.pump(kLockPinVerifyDelay);
      expect(pins, isEmpty);
    }
    await enterPin();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.pump(const Duration(milliseconds: 40));
    expect(pins, isEmpty);
    await tester.pump(kLockPinVerifyDelay);
    expect(pins, ['1112']);
  });
}
