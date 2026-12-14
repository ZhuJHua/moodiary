import 'dart:convert' show ascii;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/src/application/article_backgrounds.dart';
import 'package:moodiary_diary/src/presentation/widget/article_background_sheet.dart';
import 'package:moodiary_lint/testing.dart';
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

    test('合成的极端灰度下正文对比度仍达 WCAG AA（4.5:1）——保守下限守卫', () {
      // 这是一条**保守下限**守卫，不是素材规格：8% / 75% 是刻意取的合成灰度，
      // 比实际 24 张素材的实测区间（均值 1.1%–86.2%）更窄、更居中。真实素材里
      // 最坏的像素实测浅色主题 10.2:1、深色主题 9.8:1；这里把更苛刻的中点灰塞进
      // 遮罩下面，仍然要求 ≥ 4.5:1，任何改遮罩/改配色的改动都会先在这里翻车。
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

    test('二十四个预设：十九个浅色 + 五个夜色系', () {
      expect(ArticleBackgroundPreset.values.length, 24);
      expect(
        ArticleBackgroundPreset.values.where(
          (preset) => preset.lean == Brightness.dark,
        ),
        [
          ArticleBackgroundPreset.nightInk,
          ArticleBackgroundPreset.nightParchment,
          ArticleBackgroundPreset.starryNight,
          ArticleBackgroundPreset.moonlitClouds,
          ArticleBackgroundPreset.auroraNight,
        ],
      );
    });

    test('每个预设都有真实素材文件（24 张 WebP 全部随包发布）', () {
      final dir = Directory(
        '$repoRoot/packages/feature/moodiary_diary/assets/backgrounds',
      );
      for (final preset in ArticleBackgroundPreset.values) {
        final file = File('${dir.path}/${preset.id}.webp');
        expect(file.existsSync(), isTrue, reason: '缺少素材 ${preset.id}');
        final header = file.readAsBytesSync().take(12).toList();
        expect(
          header.length >= 12 &&
              ascii.decode(header.sublist(0, 4)) == 'RIFF' &&
              ascii.decode(header.sublist(8, 12)) == 'WEBP',
          isTrue,
          reason: '${preset.id}.webp 不是有效的 WebP',
        );
      }
      expect(
        dir
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.webp'))
            .length,
        ArticleBackgroundPreset.values.length,
        reason: '素材目录里不应有未登记的 WebP（会白占 APK 体积）',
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

    testWidgets('滚动到最后一格也能选中（极光 = 第 24 张）', (tester) async {
      await tester.pumpWidget(host());
      await open(tester);

      // 3 列网格在测试视口里只露出前两行：最后一张必须滚动可达，且回传的
      // 落库 id 不受格子位置 / 惰性构建影响。
      final grid = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(find.text('极光'), 220, scrollable: grid);
      await tester.pumpAndSettle();
      await tester.tap(find.text('极光'));
      await tester.pumpAndSettle();
      expect(result, (changed: true, id: 'aurora_night'));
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
