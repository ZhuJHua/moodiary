import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/testing.dart';

const _previewColors = {
  Brightness.light: {
    MoodPalette.classic: [
      0xFFD4382F,
      0xFFF0936B,
      0xFFD8D5CD,
      0xFF79C26A,
      0xFF2A9356,
    ],
    MoodPalette.blueOrange: [
      0xFF4467C4,
      0xFF89A8E2,
      0xFFD4D1C9,
      0xFFF2A13E,
      0xFFD45A1E,
    ],
  },
  Brightness.dark: {
    MoodPalette.classic: [
      0xFFEF5A50,
      0xFFF7B08F,
      0xFF66645F,
      0xFF8FD27F,
      0xFF34A35B,
    ],
    MoodPalette.blueOrange: [
      0xFF5F84DE,
      0xFFA3BDEE,
      0xFF6B6964,
      0xFFF4B35E,
      0xFFE06A2C,
    ],
  },
};

void main() {
  setUpAll(setupPluralResolvers);
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      '$brightness settings previews keep each palette’s colors across accent changes',
      (tester) async {
        final accent = ValueNotifier(MuiAccent.blue);
        addTearDown(accent.dispose);
        MoodiaryKVs.moodPalette.set(MoodPalette.blueOrange.name);
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            child: TranslationProvider(
              child: ValueListenableBuilder<MuiAccent>(
                valueListenable: accent,
                builder: (context, value, _) => MuiTestApp(
                  brightness: brightness,
                  accent: value,
                  locale: const Locale('zh'),
                  home: MScaffold(
                    body: Column(
                      children: [
                        for (final palette in MoodPalette.values)
                          Row(
                            children: [
                              for (final mood in DiaryMood.values)
                                MoodGlyph(
                                  mood: mood,
                                  size: 18,
                                  palette: palette,
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        for (final value in [MuiAccent.blue, MuiAccent.teal, MuiAccent.gray]) {
          accent.value = value;
          await tester.pumpAndSettle();
          expect(find.byType(MoodGlyph), findsNWidgets(10));
          for (final palette in MoodPalette.values) {
            for (final mood in DiaryMood.values) {
              final glyph = find.byWidgetPredicate(
                (widget) =>
                    widget is MoodGlyph &&
                    widget.palette == palette &&
                    widget.mood == mood,
              );
              final expected =
                  _previewColors[brightness]![palette]![mood.index];
              expect(glyph, paints..circle(color: Color(expected)));
            }
          }
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
