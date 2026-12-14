import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/src/application/article_backgrounds.dart';
import 'package:moodiary_diary/src/presentation/widget/article_background_sheet.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

double _contrast(double first, double second) {
  final hi = first > second ? first : second;
  final lo = first > second ? second : first;
  return (hi + .05) / (lo + .05);
}

void main() {
  group('文章背景预设表', () {
    test('id 唯一、落库值稳定，素材路径跟着 id 走', () {
      final ids = [
        for (final preset in ArticleBackgroundPreset.values) preset.id,
      ];
      expect(ids.toSet().length, ids.length);
      for (final preset in ArticleBackgroundPreset.values) {
        expect(preset.id, matches(RegExp(r'^[a-z][a-z0-9_]*$')));
        expect(preset.assetName, 'assets/backgrounds/${preset.id}.webp');
        expect(
          (preset.image as AssetImage).package,
          ArticleBackgroundPreset.assetPackage,
        );
      }
    });

    test('fromId 只认识已登记的 id，未知 / 空值视为无背景', () {
      for (final preset in ArticleBackgroundPreset.values) {
        expect(ArticleBackgroundPreset.fromId(preset.id), preset);
      }
      expect(ArticleBackgroundPreset.fromId(null), isNull);
      expect(ArticleBackgroundPreset.fromId(''), isNull);
      expect(ArticleBackgroundPreset.fromId('retired_preset'), isNull);
    });

    test('遮罩始终是部分透明', () {
      for (final preset in ArticleBackgroundPreset.values) {
        expect(preset.scrimFor(Brightness.light), inExclusiveRange(0, 1));
        expect(preset.scrimFor(Brightness.dark), inExclusiveRange(0, 1));
      }
    });

    test('素材亮度夹逼内，两种主题的正文对比度都达 WCAG AA（4.5:1）', () {
      // 素材规格：最暗 1% >= 8% 亮度，最亮 1% <= 75%（见 assets/backgrounds 约定）。
      const bounds = [.08, .75];
      for (final brightness in Brightness.values) {
        final colors = resolveColorScheme(brightness, MuiAccent.gray);
        final textLuminance = colors.text.computeLuminance();
        for (final preset in ArticleBackgroundPreset.values) {
          final scrim = preset.scrimFor(brightness);
          for (final value in bounds) {
            // 用 sRGB 通道等于亮度下限/上限的灰块做最坏像素（比按亮度换算更严）。
            final worst = Color.from(
              alpha: 1,
              red: value,
              green: value,
              blue: value,
            );
            final composite = Color.alphaBlend(
              colors.background.withValues(alpha: scrim),
              worst,
            );
            expect(
              _contrast(textLuminance, composite.computeLuminance()),
              greaterThanOrEqualTo(4.5),
              reason: '${preset.id} / $brightness / 灰度 $value',
            );
          }
        }
      }
    });

    test('十个预设，其中只有一个深色倾向', () {
      expect(ArticleBackgroundPreset.values.length, 10);
      expect(
        ArticleBackgroundPreset.values.where(
          (preset) => preset.lean == Brightness.dark,
        ),
        [ArticleBackgroundPreset.nightInk],
      );
    });
  });

  group('文章背景选择器', () {
    ({bool changed, String? id})? result;

    Widget host() => muiTestApp(
      Builder(
        builder: (context) => Center(
          child: MButton(
            variant: .plain,
            label: 'open',
            onPressed: () async {
              result = await ArticleBackgroundSheet.pick(context);
            },
          ),
        ),
      ),
    );

    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    setUp(() => result = null);

    testWidgets('选中的预设回传落库 id', (tester) async {
      await tester.pumpWidget(host());
      await open(tester);

      expect(find.text('无'), findsOneWidget);
      expect(find.text('薄雾'), findsOneWidget);

      await tester.tap(find.text('薄雾'));
      await tester.pumpAndSettle();
      expect(result, (changed: true, id: 'mist_gray'));
    });

    testWidgets('「无」明确清空背景，和取消区分开', (tester) async {
      await tester.pumpWidget(host());
      await open(tester);

      await tester.tap(find.text('无'));
      await tester.pumpAndSettle();
      expect(result, (changed: true, id: null));
    });
  });
}
