import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show Brightness;

/// 单篇日记（文章）可选的背景预设。
///
/// [id] 是落库值：写入 `diaries.background`、随日记 JSON 同步与备份，**只增不改**，
/// 否则旧日记的背景会在新版本里丢失。素材由本包的
/// `assets/backgrounds/<id>.webp` 提供（见 pubspec 的 assets 声明），
/// 尺寸 1080×2340、不透明；实测每张 SRGB 亮度均值 33%–56%、p1 ≥ 25%、p99 ≤ 66%
/// （生成约束是整体落在中间调，正文不用跟高光抢对比度）。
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

  /// 唯一的深色预设。
  nightInk('night_ink', .dark);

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
  /// 底线是 WCAG AA：把 8%–75% 的最坏灰度像素塞到遮罩下面，两种主题下正文
  /// （`theme.colors.text`）与合成色的对比度仍需 ≥ 4.5:1；测试
  /// `article_background_test.dart` 正是断言这条底线（同表、同亮度区间）。
  /// 实测这两个数值下最坏也有约 10:1，余量留给将来的素材。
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
