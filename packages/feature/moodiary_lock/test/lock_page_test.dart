import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_lock/moodiary_lock.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

final _mui = buildMuiTheme(brightness: Brightness.light);

void main() {
  late int verifyCalls;

  setUp(() {
    verifyCalls = 0;
    final secure = MemorySecureKVStorage();
    secure.data['password'] = r'$argon2-stored';
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    SecureKVStore.installForTesting(secure);
    addTearDown(SecureKVStore.resetForTesting);
    final verifier = AppLockPin.verifier;
    final hasher = AppLockPin.hasher;
    addTearDown(() async {
      await AppLockPin.clear();
      AppLockPin.verifier = verifier;
      AppLockPin.hasher = hasher;
    });
  });

  Widget host() => ProviderScope(
    retry: (_, _) => null,
    child: TranslationProvider(
      child: MuiTestApp(
        theme: _mui,
        locale: const Locale('zh'),
        home: const LockPage(lockType: 'pause'),
      ),
    ),
  );

  Future<void> enterPin(WidgetTester t, String pin) async {
    for (final d in pin.split('')) {
      await t.tap(find.text(d));
      await t.pump();
    }
    await t.pump(kLockPinVerifyDelay + const Duration(milliseconds: 1));
    await t.pump();
  }

  Future<void> settleFailure(WidgetTester t) async {
    await t.pump(kLockClearDelay + const Duration(milliseconds: 20));
    await t.pump(kLockPinShakeDuration * 2 + const Duration(milliseconds: 20));
    await t.pump();
  }

  testWidgets('校验在飞时退格与输入都被挡住', (t) async {
    final gate = Completer<bool>();
    AppLockPin.verifier = (hash, pin) {
      verifyCalls += 1;
      return gate.future;
    };
    await t.pumpWidget(host());
    await enterPin(t, '1111');
    expect(verifyCalls, 1, reason: '校验已发起且在飞');

    await t.tap(find.byIcon(LucideIcons.delete));
    await t.pump();
    await t.tap(find.text('2'));
    await t.pump(const Duration(milliseconds: 200));

    gate.complete(false);
    await t.pump();
    await settleFailure(t);
    expect(verifyCalls, 1, reason: '整个飞行窗口只允许一次校验');
    expect(find.textContaining('还剩 4 次'), findsOneWidget);
  });

  testWidgets('连错五次进入冷却；冷却期输入无效；冷却结束提示消失', (t) async {
    AppLockPin.verifier = (hash, pin) async {
      verifyCalls += 1;
      return false;
    };
    await t.pumpWidget(host());

    for (var i = 0; i < 5; i++) {
      await enterPin(t, '1111');
      await settleFailure(t);
    }
    expect(verifyCalls, 5);
    expect(find.textContaining('尝试过多'), findsOneWidget);

    await enterPin(t, '2222');
    expect(verifyCalls, 5, reason: '冷却期输入必须被挡住');

    await t.pump(
      const Duration(seconds: 30) + const Duration(milliseconds: 20),
    );
    await t.pump();
    expect(find.textContaining('尝试过多'), findsNothing);
  });

  testWidgets('校验通过：不计失败、进入已解锁态', (t) async {
    AppLockPin.verifier = (hash, pin) async {
      verifyCalls += 1;
      return pin == '1234';
    };
    await t.pumpWidget(host());
    await enterPin(t, '1234');
    await t.pump(kLockClearDelay + const Duration(milliseconds: 20));
    expect(verifyCalls, 1);
    expect(find.textContaining('还剩'), findsNothing);
    expect(find.byIcon(LucideIcons.lockOpen), findsOneWidget);
    await t.tap(find.text('1'), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 200));
    expect(verifyCalls, 1);
    await t.pump(kLockClearDelay + const Duration(milliseconds: 20));
  });

  testWidgets('设置密码异步保存期间键盘退格重输不会重复保存或误弹底层路由', (t) async {
    await AppLockPin.clear();
    final saveGate = Completer<String>();
    var hashCalls = 0;
    AppLockPin.hasher = (pin) {
      hashCalls += 1;
      return saveGate.future;
    };

    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: TranslationProvider(
          child: MuiTestApp(
            theme: _mui,
            locale: const Locale('zh'),
            home: Builder(
              builder: (context) => MScaffold(
                body: Center(
                  child: MButton(
                    label: 'open-settings',
                    onPressed: () => Navigator.of(context).push<void>(
                      MPageRoute<void>(
                        builder: (_) => const MScaffold(
                          body: Column(
                            children: [Text('settings-route'), AppLockTile()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open-settings'));
    await t.pumpAndSettle();
    expect(find.text('settings-route'), findsOneWidget);

    await t.tap(find.byType(MSwitch));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(LockPinPad), findsOneWidget);

    Future<void> typePin() async {
      for (final key in const [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
      ]) {
        await t.sendKeyEvent(key);
        await t.pump();
      }
      await t.pump(kLockPinVerifyDelay + const Duration(milliseconds: 1));
      await t.pump();
    }

    // First entry + confirm entry via keyboard in touch density.
    await typePin();
    await typePin();
    expect(hashCalls, 1);

    // While async save is in flight, Backspace + re-entering last digit is ignored.
    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.digit4);
    await t.pump(kLockPinVerifyDelay + const Duration(milliseconds: 1));
    await t.pump();
    expect(hashCalls, 1);

    saveGate.complete(r'$argon2-new');
    await t.pump();
    // During sheet exit animation, keyboard re-entry is still ignored.
    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    await t.sendKeyEvent(LogicalKeyboardKey.digit4);
    await t.pumpAndSettle();

    expect(hashCalls, 1);
    expect(find.byType(LockPinPad), findsNothing);
    expect(find.text('settings-route'), findsOneWidget);
  });

  testWidgets('异步保存期间被上层路由覆盖时，完成后仍会移除自身而不弹出上层路由', (t) async {
    await AppLockPin.clear();
    final saveGate = Completer<String>();
    AppLockPin.hasher = (_) => saveGate.future;

    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: TranslationProvider(
          child: MuiTestApp(
            theme: _mui,
            locale: const Locale('zh'),
            home: const MScaffold(
              body: Column(children: [Text('settings-route'), AppLockTile()]),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.byType(MSwitch));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(LockPinPad), findsOneWidget);

    Future<void> typePin() async {
      for (final key in const [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
      ]) {
        await t.sendKeyEvent(key);
        await t.pump();
      }
      await t.pump(kLockPinVerifyDelay + const Duration(milliseconds: 1));
      await t.pump();
    }

    await typePin();
    await typePin();

    // Push a covering route (like LockPage on app pause) while save is in flight.
    final nav = Navigator.of(t.element(find.byType(LockPinPad)));
    nav.push<void>(
      MPageRoute<void>(
        builder: (_) => const MScaffold(body: Text('covering-route')),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('covering-route'), findsOneWidget);

    saveGate.complete(r'$argon2-new');
    await t.pumpAndSettle();

    // Covering route stays active; setup sheet underneath was removed cleanly.
    expect(find.text('covering-route'), findsOneWidget);
    expect(find.byType(LockPinPad, skipOffstage: false), findsNothing);
    nav.pop();
    await t.pumpAndSettle();
    expect(find.text('settings-route'), findsOneWidget);
  });
}
