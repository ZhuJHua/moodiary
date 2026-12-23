import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_send_controller.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_widgets.dart';
import 'package:moodiary_sync/src/presentation/lan/mobile_lan_send_page.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _app(Widget home) {
  return TranslationProvider(child: MuiTestApp(home: home));
}

void main() {
  test(
    'invalid ports do not replace the saved target or start a transfer',
    () async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.lanSendTarget.set('old.local');
      final controller = LanSendController();
      addTearDown(controller.dispose);
      for (final port in ['0', 'abc', '65536']) {
        final error = await controller.send(
          'host.local:$port',
          '123456',
          archive: () => fail('unexpected archive'),
          http: () => fail('unexpected HTTP client'),
          register: () => fail('unexpected transfer'),
        );
        expect(error, l10n.sync.lanBadAddress);
        expect(controller.savedTarget, 'old.local');
        expect(controller.running, isFalse);
      }
    },
  );

  testWidgets(
    'address restores the saved target and submits the trimmed edit',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.lanSendTarget.set('old.local');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localArchiveProvider.overrideWith(
              (_) => throw StateError('offline'),
            ),
          ],
          child: _app(const MobileLanSendPage()),
        ),
      );
      final address = find.descendant(
        of: find.byType(MField),
        matching: find.byType(EditableText),
      );
      final field = tester.widget<EditableText>(address);
      expect(field.controller.text, 'old.local');
      expect(field.keyboardType, TextInputType.url);
      await tester.enterText(address, '  peer.local:9876  ');
      await tester.enterText(
        find.descendant(
          of: find.byType(LanPinInput),
          matching: find.byType(EditableText),
        ),
        '123456',
      );
      await tester.pump();
      final send = find.text(l10n.sync.lanSendAction);
      await tester.ensureVisible(send);
      await tester.tap(send);
      await tester.pump();
      expect(MoodiaryKVs.lanSendTarget.get(), 'peer.local:9876');
    },
  );

  testWidgets('PIN filters input, exposes one field and reopens the keyboard', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    Future<void> pump({required bool enabled}) => tester.pumpWidget(
      _app(
        Center(
          child: LanPinInput(controller: controller, enabled: enabled),
        ),
      ),
    );
    await pump(enabled: true);
    final firstDigit = tester.getCenter(find.byType(AnimatedContainer).first);
    await tester.tapAt(firstDigit);
    await tester.pump();
    final field = tester.widget<EditableText>(find.byType(EditableText));
    tester.testTextInput.enterText('0a12b345678');
    await tester.pump();
    expect(controller.text, '012345');
    expect(find.text('0'), findsOneWidget);
    tester.testTextInput.hide();
    expect(field.focusNode.hasPrimaryFocus, isTrue);
    await tester.tapAt(firstDigit);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    await pump(enabled: false);
    await tester.tapAt(firstDigit);
    field.focusNode.requestFocus();
    await tester.pump();
    expect(field.focusNode.hasFocus, isFalse);
    expect(tester.testTextInput.hasAnyClients, isFalse);
  });
}
