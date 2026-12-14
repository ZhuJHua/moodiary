import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _host(Widget child) => MuiTestApp(
  density: const MuiDensity.pointer(),
  home: MScaffold(
    body: Align(alignment: Alignment.topLeft, child: child),
  ),
);

void main() {
  group('LockPinPad', () {
    testWidgets(
      'accepts tap and keyboard digits/backspace and keeps keypad LTR in RTL',
      (tester) async {
        final pins = <String>[];
        final controller = LockPinPadController();
        await tester.pumpWidget(
          _host(
            Directionality(
              textDirection: TextDirection.rtl,
              child: LockPinPad(
                title: 'PIN',
                autofocus: true,
                controller: controller,
                onCompleted: pins.add,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          tester.getCenter(find.text('1')).dx,
          lessThan(tester.getCenter(find.text('2')).dx),
        );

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

        controller.clear();
        await tester.pumpAndSettle();
        await tester.tap(find.text('2'));
        await tester.tap(find.byIcon(LucideIcons.delete));
        for (final digit in ['5', '6', '7', '8']) {
          await tester.tap(find.text(digit));
        }
        await tester.pump(kLockPinVerifyDelay);
        expect(pins, ['1034', '5678']);
      },
    );

    testWidgets(
      'editing, clearing, rejecting, or disposing cancels pending submission',
      (tester) async {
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
          for (var i = 0; i < kPinLength; i++) {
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
        await tester.pump(kLockPinVerifyDelay);
        expect(pins, ['1112']);

        controller.reject();
        await tester.pump();
        await tester.pumpWidget(const SizedBox.shrink());
        controller.reject();
        expect(tester.binding.transientCallbackCount, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'disabled state blocks focus, biometric taps, and pending verification',
      (tester) async {
        var bioTaps = 0;
        final pins = <String>[];
        final enabled = ValueNotifier<bool>(true);
        addTearDown(enabled.dispose);
        await tester.pumpWidget(
          _host(
            ValueListenableBuilder<bool>(
              valueListenable: enabled,
              builder: (_, isEnabled, _) => LockPinPad(
                title: 'PIN',
                enabled: isEnabled,
                autofocus: true,
                showBiometric: true,
                onBiometric: () => bioTaps++,
                onCompleted: pins.add,
              ),
            ),
          ),
        );

        await tester.tap(find.byIcon(LucideIcons.fingerprintPattern));
        expect(bioTaps, 1);

        for (var i = 0; i < kPinLength; i++) {
          await tester.tap(find.text('1'));
        }
        enabled.value = false;
        await tester.pump();
        await tester.tap(
          find.byIcon(LucideIcons.fingerprintPattern),
          warnIfMissed: false,
        );
        await tester.pump(kLockPinVerifyDelay);
        expect(bioTaps, 1);
        expect(pins, isEmpty);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(Focus.of(tester.element(find.text('PIN'))).hasFocus, isFalse);
      },
    );
  });
}
