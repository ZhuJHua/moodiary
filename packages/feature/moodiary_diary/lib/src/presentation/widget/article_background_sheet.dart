import 'package:moodiary_diary/src/application/article_backgrounds.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

/// 文章背景选择器。
///
/// 返回值用记录表达三种结果，避免把「取消」和「无背景」混成同一个 null：
/// `(changed: false, id: null)` 表示用户直接关掉面板；
/// `(changed: true, id: null)` 表示明确选了「无」；
/// `(changed: true, id: 'paper_sand')` 表示选了某个预设。
abstract final class ArticleBackgroundSheet {
  static const String _none = '';

  static Future<({bool changed, String? id})> pick(
    BuildContext context, {
    String? current,
  }) async {
    final selected = ArticleBackgroundPreset.fromId(current);
    final result = await MSheet.show<String>(
      context,
      builder: (context) => _Sheet(selected: selected),
    );
    if (result == null) return (changed: false, id: current);
    if (result == _none) return (changed: true, id: null);
    return (changed: true, id: result);
  }

  static String label(BuildContext context, ArticleBackgroundPreset? preset) =>
      switch (preset) {
        null => context.l10n.diary.backgroundNone,
        .mistGray => context.l10n.diary.backgroundMistGray,
        .dawnBlush => context.l10n.diary.backgroundDawnBlush,
        .duskViolet => context.l10n.diary.backgroundDuskViolet,
        .forestTeal => context.l10n.diary.backgroundForestTeal,
        .oceanBlue => context.l10n.diary.backgroundOceanBlue,
        .autumnAmber => context.l10n.diary.backgroundAutumnAmber,
        .springBloom => context.l10n.diary.backgroundSpringBloom,
        .summerGlow => context.l10n.diary.backgroundSummerGlow,
        .winterFrost => context.l10n.diary.backgroundWinterFrost,
        .cottonPaper => context.l10n.diary.backgroundCottonPaper,
        .kraftPaper => context.l10n.diary.backgroundKraftPaper,
        .ruledNotebook => context.l10n.diary.backgroundRuledNotebook,
        .gridNotebook => context.l10n.diary.backgroundGridNotebook,
        .dottedNotebook => context.l10n.diary.backgroundDottedNotebook,
        .bookPage => context.l10n.diary.backgroundBookPage,
        .bookVintage => context.l10n.diary.backgroundBookVintage,
        .childStorybook => context.l10n.diary.backgroundChildStorybook,
        .babyCream => context.l10n.diary.backgroundBabyCream,
        .babyBlush => context.l10n.diary.backgroundBabyBlush,
        .nightInk => context.l10n.diary.backgroundNightInk,
        .nightParchment => context.l10n.diary.backgroundNightParchment,
        .starryNight => context.l10n.diary.backgroundStarryNight,
        .moonlitClouds => context.l10n.diary.backgroundMoonlitClouds,
        .auroraNight => context.l10n.diary.backgroundAuroraNight,
      };
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.selected});

  final ArticleBackgroundPreset? selected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight:
            MediaQuery.sizeOf(context).height * .7 -
            48 -
            MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: MSheetScaffold<String>(
        title: l10n.diary.backgroundTitle,
        subtitle: l10n.diary.backgroundHint,
        icon: LucideIcons.image,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              14,
              14,
              14,
              14 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: .66,
              ),
              delegate: SliverChildListDelegate.fixed([
                _Tile(
                  label: l10n.diary.backgroundNone,
                  selected: selected == null,
                  onTap: () =>
                      Navigator.of(context).pop(ArticleBackgroundSheet._none),
                  placeholder: const Icon(LucideIcons.ban, size: 22),
                ),
                for (final preset in ArticleBackgroundPreset.values)
                  _Tile(
                    label: ArticleBackgroundSheet.label(context, preset),
                    selected: selected == preset,
                    // 缩略图只解码成小图：1080×2340 原图铺三个一列会白占内存。
                    image: ResizeImage(
                      preset.image,
                      width: 360,
                      allowUpscaling: false,
                    ),
                    scrim: preset.scrimFor(context.theme.brightness),
                    onTap: () => Navigator.of(context).pop(preset.id),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.image,
    this.scrim = 0,
    this.placeholder,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// null 时只画当前主题底色（即「无背景」）。
  final ImageProvider? image;
  final double scrim;
  final Widget? placeholder;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final radius = theme.containerRadius(.group);
    final image = this.image;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: MSurface(
        radius: radius,
        color: colors.fillSubtle,
        clipBehavior: Clip.antiAlias,
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (image == null)
              ColoredBox(
                color: colors.background,
                child: Center(child: placeholder),
              )
            else ...[
              Image(
                image: image,
                fit: BoxFit.cover,
                // 与正文里一致：缩略图也按底部对齐裁切，缩略图里看到的就是
                // 实际显示的下半部分（文字区域的裁切方向不会「跳」）。
                alignment: Alignment.bottomCenter,
                excludeFromSemantics: true,
                errorBuilder: (context, error, stack) =>
                    ColoredBox(color: colors.fillSubtle),
              ),
              ColoredBox(color: colors.background.withValues(alpha: scrim)),
            ],
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (selected
                                  ? theme.typography.bodySmall.emphasized
                                  : theme.typography.bodySmall)
                              .text
                              .copyWith(
                                color: selected
                                    ? colors.accentText
                                    : colors.textMuted,
                              ),
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 4),
                    Icon(LucideIcons.check, size: 14, color: colors.accentText),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
