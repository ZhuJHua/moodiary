import 'dart:ui' show CheckedState;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_editor/src/presentation/mobile_editor_toolbar_setting_page.dart';
import 'package:moodiary_editor/src/toolbar/mobile_insert_panel.dart';
import 'package:moodiary_editor/src/toolbar/toolbar_tools.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
  });

  testWidgets('the insert panel only offers supported capture actions', (
    tester,
  ) async {
    for (final supported in [true, false]) {
      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            home: MobileInsertPanel(
              inTable: false,
              canTakePhoto: supported,
              onInsert: (_) {},
            ),
          ),
        ),
      );
      expect(
        find.byIcon(LucideIcons.camera),
        supported ? findsOneWidget : findsNothing,
      );
      expect(find.byIcon(LucideIcons.images), findsOneWidget);
    }
  });

  testWidgets('tool row exposes checked semantics only in removal mode', (
    tester,
  ) async {
    ToolbarPrefs.save([.bold, .insert, .format, .italic]);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            filePickerProvider.overrideWithValue(
              NativeFilePicker(onImagesSkipped: (_) {}),
            ),
          ],
          child: TranslationProvider(
            child: const MuiTestApp(home: MobileEditorToolbarSettingPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final row = find.byType(MListTile).first;
      final label = tester.widget<MListTile>(row).title;
      expect(label, l10n.editor.toolbar.bold);
      expect(find.text(l10n.editor.toolbar.insert), findsNothing);
      expect(
        tester.getSemantics(row).getSemanticsData().flagsCollection.isChecked,
        CheckedState.none,
      );
      await tester.tap(find.byTooltip(l10n.editor.toolbar.removeTools));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(row),
        matchesSemantics(
          label: label,
          hasCheckedState: true,
          isChecked: false,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasFocusAction: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(row),
        matchesSemantics(
          label: label,
          hasCheckedState: true,
          isChecked: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasFocusAction: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.byTooltip(l10n.common.close));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(row).getSemanticsData().flagsCollection.isChecked,
        CheckedState.none,
      );
      await tester.tap(find.byTooltip(l10n.editor.toolbar.removeTools));
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.editor.toolbar.remove));
      await tester.pumpAndSettle();
      expect(ToolbarPrefs.load(), [
        ToolbarTool.format,
        ToolbarTool.insert,
        ToolbarTool.italic,
      ]);
    } finally {
      semantics.dispose();
    }
  });
}
