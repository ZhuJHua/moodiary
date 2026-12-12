import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/settings/presentation/font_page.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _EmptyFontController extends FontController {
  @override
  Future<List<Font>> build() async => const [];
}

void main() {
  testWidgets(
    'font picker cards use G2 corners strictly smaller than enclosing MSurface on touch and pointer densities',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      SecureKVStore.installForTesting(MemorySecureKVStorage());
      addTearDown(KVStore.resetForTesting);
      addTearDown(SecureKVStore.resetForTesting);

      for (final density in const [MuiDensity.touch(), MuiDensity.pointer()]) {
        final base = buildMuiTheme(brightness: .light);
        final theme = base.copyWith(
          tokens: base.tokens.copyWith(density: density),
        );
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              fontControllerProvider.overrideWith(_EmptyFontController.new),
            ],
            child: TranslationProvider(
              child: MuiTestApp(
                home: MuiTheme(data: theme, child: const FontPage()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final outer = theme.containerRadius(.group);
        final expectedInner = MuiRadius.forHeight(density.controlMd);
        expect(expectedInner, lessThan(outer));

        final fontCard = tester.widget<AnimatedContainer>(
          find.ancestor(
            of: find.text('Aa'),
            matching: find.byType(AnimatedContainer),
          ),
        );
        final fontShape =
            (fontCard.decoration! as ShapeDecoration).shape
                as RoundedSuperellipseBorder;
        expect(
          fontShape.borderRadius.resolve(TextDirection.ltr).topLeft.x,
          expectedInner,
        );

        final addCard = tester.widget<DecoratedBox>(
          find
              .ancestor(
                of: find.byIcon(LucideIcons.plus),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final addShape =
            (addCard.decoration as ShapeDecoration).shape
                as RoundedSuperellipseBorder;
        expect(
          addShape.borderRadius.resolve(TextDirection.ltr).topLeft.x,
          expectedInner,
        );
      }
    },
  );
}
