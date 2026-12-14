import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show Brightness;

/// 单篇日记（文章）可选的背景预设。
///
/// [id] 是落库值：写入 `diaries.background`、随日记 JSON 同步与备份，**只增不改**，
/// 否则旧日记的背景会在新版本里丢失。素材由本包的
/// `assets/backgrounds/<id>.webp` 提供（见 pubspec 的 assets 声明），
/// 尺寸 1080×2340、不透明 WebP，最终随包 23 张。全部实测过：SRGB 相对亮度均值
/// 1.1%（starry_night）–86.2%（dotted_notebook），p01 最低 0.4%，p99 最高 89.2%。
///
/// **图像原样显示**：绘制时不再压任何遮罩 / 着色层（用户明确要求「只显示背景
/// 本身」），因此这里也没有逐张或逐主题的亮度参数。代价是正文（颜色仍只取主题）
/// 在极端素材上可能不够清晰——例如浅色主题的深色近黑正文压在 starry_night 上
/// 对比度只有约 1.2:1，反之深色主题的浅色正文压在 dotted_notebook 上约 1.1:1。
/// 这是刻意的取舍：不要在恢复遮罩式对比度上再加东西，也不要给素材换色。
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

  // 夜色系：偏暗（原样显示，深色主题下正文可能看不清，取舍见类注释）。
  nightInk('night_ink', .dark),
  nightParchment('night_parchment', .dark),
  starryNight('starry_night', .dark),
  auroraNight('aurora_night', .dark);

  const ArticleBackgroundPreset(this.id, this.lean);

  final String id;

  /// 素材色调倾向（浅色纸质感 / 深色夜色）。只是元数据：绘制不看它，
  /// 选择器也不分组，测试用它保证深色预设就是 (night_ink, night_parchment,
  /// starry_night, aurora_night) 这一组。
  final Brightness lean;

  /// 素材所在包（Flutter 会把包内 assets 打成 `packages/<包名>/...`）。
  static const String assetPackage = 'moodiary_diary';

  String get assetName => 'assets/backgrounds/$id.webp';

  ImageProvider get image => AssetImage(assetName, package: assetPackage);

  /// 落库值 -> 预设；未知 / 空值一律视为无背景。
  ///
  /// 这是一条数据安全底线：预设被移除（例如 moonlit_clouds）、旧版本残留或跨设备
  /// 同步来的新 id，都只会让那篇日记回到主题底色，**不会**报错，也不会改写已经
  /// 存下来的 id —— 反悔或降级时原文还在。
  static ArticleBackgroundPreset? fromId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final preset in values) {
      if (preset.id == id) return preset;
    }
    return null;
  }
}
