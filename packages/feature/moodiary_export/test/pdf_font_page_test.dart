import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_export/src/presentation/pdf_font_page.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'each PDF font is one selectable button and activation returns its file name',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        ProviderScope(
          child: TranslationProvider(
            child: MuiTestApp(
              navigatorKey: navigator,
              home: const SizedBox.shrink(),
            ),
          ),
        ),
      );

      const fonts = [
        Font(fontFileName: 'First.ttf', fontWghtAxisMap: {}),
        Font(fontFileName: 'Second.otf', fontWghtAxisMap: {}),
      ];
      final result = navigator.currentState!.push<String>(
        MPageRoute(
          builder: (_) => PdfFontPage(
            selected: fonts.first.fontFileName,
            loadFonts: () async => fonts,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mark = tester.element(find.byIcon(LucideIcons.check));
      expect(IconTheme.of(mark).color, mark.theme.colors.onAccentSoft);
      for (final font in fonts) {
        final node = find.semantics.byLabel(font.fontFamily).evaluate().single;
        expect(node.childrenCount, 0);
        expect(
          node,
          isSemantics(
            hasSelectedState: true,
            isSelected: font == fonts.first,
            isButton: true,
            hasTapAction: true,
          ),
        );
      }
      tester.semantics.tap(find.semantics.byLabel('Second'));
      await tester.pumpAndSettle();
      expect(find.byType(PdfFontPage), findsNothing);
      expect(await result, 'Second.otf');
    },
  );
}
