import 'dart:convert' show ascii;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/src/application/article_backgrounds.dart';
import 'package:moodiary_diary/src/presentation/widget/article_background_sheet.dart';
import 'package:moodiary_lint/testing.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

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

    test('二十三个预设：十九个浅色 + 四个夜色系', () {
      expect(ArticleBackgroundPreset.values.length, 23);
      expect(
        ArticleBackgroundPreset.values.where(
          (preset) => preset.lean == Brightness.dark,
        ),
        [
          ArticleBackgroundPreset.nightInk,
          ArticleBackgroundPreset.nightParchment,
          ArticleBackgroundPreset.starryNight,
          ArticleBackgroundPreset.auroraNight,
        ],
      );
    });

    test('每个预设都有真实素材文件（23 张 WebP 全部随包发布）', () {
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

  test('被移除的预设 id 安全回退：不识别、不改写，只是没有背景', () {
    // moonlit_clouds 已随用户要求下线；旧日记 / 其他设备同步来的值必须无害。
    expect(ArticleBackgroundPreset.fromId('moonlit_clouds'), isNull);
    expect(
      ArticleBackgroundPreset.values.any(
        (preset) => preset.id == 'moonlit_clouds',
      ),
      isFalse,
    );
    // 落库值本身不动：调用方拿到 null 只决定「不画图」，并不触发删除或改写。
    const stored = 'moonlit_clouds';
    expect(ArticleBackgroundPreset.fromId(stored), isNull);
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

    testWidgets('滚动到最后一格也能选中（极光 = 第 23 张）', (tester) async {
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

    testWidgets('缩略图只显示素材本身：网格里没有盖在图上的颜色层', (tester) async {
      await tester.pumpWidget(host());
      await open(tester);

      final colors = MuiTheme.of(tester.element(find.text('薄雾'))).colors;
      // 「无」那一格用主题底色表示空背景，是唯一允许的主题底色块；
      // 如果重新给缩略图加遮罩，这里会立刻变成 25 个并失败。
      expect(
        find.descendant(
          of: find.byType(SliverGrid),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ColoredBox && widget.color == colors.background,
          ),
        ),
        findsOneWidget,
      );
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
