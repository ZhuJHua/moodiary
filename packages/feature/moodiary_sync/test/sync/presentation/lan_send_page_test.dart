import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/presentation/lan_send_page.dart';
import 'package:moodiary_sync/src/presentation/widget/lan_widgets.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _app(Widget home) {
  return TranslationProvider(child: MuiTestApp(home: home));
}

void main() {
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
          child: _app(const LanSendPage()),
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
    expect(field.keyboardType, TextInputType.number);
    expect(field.showCursor, isFalse);
    expect(field.enableInteractiveSelection, isFalse);
    tester.testTextInput.enterText('0a12b345678');
    await tester.pump();
    expect(controller.text, '012345');
    expect(find.text('0'), findsOneWidget);
    final fields = find.semantics.byPredicate(
      (node) => node.flagsCollection.isTextField,
    );
    expect(
      fields.evaluate().single,
      isSemantics(label: l10n.sync.lanPin, value: '012345', isEnabled: true),
    );
    expect(find.semantics.byLabel('0'), findsNothing);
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
    expect(
      fields.evaluate().single,
      isSemantics(isEnabled: false, isReadOnly: true),
    );
  });
}
