import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_editor/src/toolbar/toolbar_button.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _AxTreeTestBinding extends AutomatedTestWidgetsFlutterBinding {
  final axTree = AxTreeVerifier();

  static _AxTreeTestBinding ensureInitialized() =>
      _instance ??= _AxTreeTestBinding();

  static _AxTreeTestBinding? _instance;

  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() =>
      axTree.wrap(super.createSemanticsUpdateBuilder());
}

void main() {
  final binding = _AxTreeTestBinding.ensureInitialized();

  setUp(() => binding.axTree.reset());

  testWidgets(
    'ToolbarIconButton and ToolbarNameChip hover and focus preserve AXTree integrity',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        var boldTaps = 0;
        var chipTaps = 0;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: TargetPlatform.windows,
            home: MScaffold(
              body: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    ToolbarIconButton(
                      icon: LucideIcons.bold,
                      tooltip: 'Bold',
                      onTap: () => boldTaps++,
                    ),
                    const ToolbarIconButton(
                      icon: LucideIcons.undo2,
                      tooltip: 'Undo',
                      onTap: null,
                    ),
                    ToolbarNameChip(
                      icon: LucideIcons.fileAudio,
                      name: 'Morning memo',
                      placeholder: 'Audio',
                      tooltip: 'Rename',
                      onTap: () => chipTaps++,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final boldSemantics = find.semantics.byLabel('Bold');
        final chipSemantics = find.semantics.byLabel('Morning memo');
        expect(boldSemantics.evaluate().single.tooltip, isEmpty);
        expect(chipSemantics.evaluate().single.tooltip, isEmpty);
        expect(chipSemantics.evaluate().single.hint, 'Rename');

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);

        await mouse.moveTo(tester.getCenter(find.byIcon(LucideIcons.bold)));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Bold', findRichText: true), findsOneWidget);

        await mouse.moveTo(tester.getCenter(find.byIcon(LucideIcons.undo2)));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Undo', findRichText: true), findsOneWidget);

        await mouse.moveTo(tester.getCenter(find.byType(ToolbarNameChip)));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Rename', findRichText: true), findsOneWidget);

        await mouse.moveTo(Offset.zero);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();

        tester.semantics.tap(boldSemantics);
        tester.semantics.tap(chipSemantics);
        expect(boldTaps, 1);
        expect(chipTaps, 1);

        expect(binding.axTree.batchCount, greaterThan(0));
        expect(binding.axTree.violations, isEmpty);
      } finally {
        semantics.dispose();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
