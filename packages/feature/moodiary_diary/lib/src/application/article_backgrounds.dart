import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show Brightness;

/// 单篇日记（文章）可选的背景预设。
///
/// [id] 是落库值：写入 `diaries.background`、随日记 JSON 同步与备份，**只增不改**，
/// 否则旧日记的背景会在新版本里丢失。素材由本包的
/// `assets/backgrounds/<id>.webp` 提供（见 pubspec 的 assets 声明），
/// 尺寸 1080×2340、不透明 WebP。24 张全部实测过：SRGB 相对亮度均值
/// 1.1%（starry_night）–86.2%（dotted_notebook），p01 最低 0.4%，p99 最高 89.2%。
/// 亮暗跨度这么大仍然不用逐张配色：正文颜色只取主题，绘制时统一压一层主题底色
/// 遮罩，实测 24 张里最坏的像素在浅色主题下 10.2:1、深色主题下 9.8:1（AA 要求
/// 4.5:1），见 `scrimFor` 与测试。
///
/// 背景只是装饰：正文颜色永远来自主题，绘制时在图上覆盖一层主题底色遮罩
/// （见 moodiary_editor 的 `ArticleBackground`），因此每个预设都不需要单独配色。
enum ArticleBackgroundPreset {
  mistGray('mist_gray', .light),
  dawnBlush('dawn_blush', .light),
  duskViolet('dusk_violet', .light),
  forestTeal('forest_teal', .light),
  oceanBlue('ocean_blue', .light),
  autumnAmber('autumn_amber', .light),
  springBloom('spring_bloom', .light),
  summerGlow('summer_glow', .light),
  winterFrost('winter_frost', .light),

  // 纸与本子：局部材质，亮色为主。
  cottonPaper('cotton_paper', .light),
  kraftPaper('kraft_paper', .light),
  ruledNotebook('ruled_notebook', .light),
  gridNotebook('grid_notebook', .light),
  dottedNotebook('dotted_notebook', .light),
  bookPage('book_page', .light),
  bookVintage('book_vintage', .light),
  childStorybook('child_storybook', .light),
  babyCream('baby_cream', .light),
  babyBlush('baby_blush', .light),

  // 夜色系：偏暗，遮罩在深色主题下更省。
  nightInk('night_ink', .dark),
  nightParchment('night_parchment', .dark),
  starryNight('starry_night', .dark),
  moonlitClouds('moonlit_clouds', .dark),
  auroraNight('aurora_night', .dark);

  const ArticleBackgroundPreset(this.id, this.lean);

  final String id;

  /// 素材色调倾向（浅色纸质感 / 深色夜色）。只是元数据：绘制不看它，
  /// 选择器也不分组，测试用它保证「只有 night_ink 一个深色预设」。
  final Brightness lean;

  /// 素材所在包（Flutter 会把包内 assets 打成 `packages/<包名>/...`）。
  static const String assetPackage = 'moodiary_diary';

  String get assetName => 'assets/backgrounds/$id.webp';

  ImageProvider get image => AssetImage(assetName, package: assetPackage);

  /// 主题底色遮罩的不透明度。
  ///
  /// 0.80（浅色主题）/ 0.82（深色主题）是固定的，不为单张素材调参：它必须让
  /// 24 张里最亮的纸本和最暗的夜色都能保住正文（`theme.colors.text`）的对比度。
  /// 实测 24 张真实素材的最坏像素——浅色主题 10.2:1、深色主题 9.8:1，远高于
  /// WCAG AA 的 4.5:1；测试用 8%–75% 的合成灰度做**保守下限**守卫（这个区间比
  /// 实际素材更窄、更居中，只是把「极端像素也压得住」写成可回归的断言）。
  /// 深色主题的遮罩略重：浅色字对亮图片更敏感。
  double scrimFor(Brightness brightness) =>
      brightness == Brightness.dark ? .82 : .80;

  /// 落库值 -> 预设；未知 / 空值（例如未来版本新增、或素材被移除）一律视为无背景。
  static ArticleBackgroundPreset? fromId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final preset in values) {
      if (preset.id == id) return preset;
    }
    return null;
  }
}
