part of '../moodiary_editor.dart';

/// 宿主页面（例如日记详情）为正文提供的文章背景。
///
/// 编辑器本身不认识任何背景预设：页面用它包住 [MoodiaryEditor]（或任意祖先），
/// 正文表面就在自身底色之下铺这张图，**图像本身原样显示**：没有遮罩、没有
/// 压暗/提亮、也没有任何着色层（用户要求「只显示背景本身」）。正文颜色仍只取
/// 主题，所以亮暗差异很大的素材会直接影响可读性——这是刻意的取舍，不要在恢复
/// 遮罩式对比度上再加东西。
///
/// 宿主应**始终**提供这一层（没有背景时 `image` 为 null），不要按有无背景增删
/// 祖先：祖先结构一变，正文的 Element 会重建，编辑状态（撤销栈、滚动位置、
/// 输入焦点）全部丢失。
class ArticleBackground extends InheritedWidget {
  const ArticleBackground({super.key, this.image, required super.child});

  /// 背景图；常用 `AssetImage`。图片按 cover、底部对齐铺满正文区域，
  /// null = 无背景（只显示主题底色）。
  final ImageProvider? image;

  static ArticleBackground? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ArticleBackground>();

  @override
  bool updateShouldNotify(ArticleBackground oldWidget) =>
      oldWidget.image != image;
}

/// [ArticleBackground] 的实际绘制层：图片 → 正文，中间不夹任何颜色层。
///
/// 两个孩子的结构恒定（无背景时第一层就是主题底色），所以换预设不会打断正文的
/// 状态；图片缺失或解码失败时同样退回主题底色，正文照常可读（背景是装饰，不是
/// 内容）。
class ArticleBackgroundLayer extends StatelessWidget {
  const ArticleBackgroundLayer({
    super.key,
    required this.background,
    required this.child,
  });

  final ArticleBackground? background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final image = background?.image;
    // 1080×2340 的整图按屏幕宽度解码就够了：cover 之后多出来的像素只会白占内存。
    final media = MediaQuery.maybeOf(context);
    final cacheWidth = media == null
        ? null
        : (media.size.width * media.devicePixelRatio).round();
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: image == null
              ? ColoredBox(color: colors.background)
              : Image(
                  image: cacheWidth == null
                      ? image
                      : ResizeImage(
                          image,
                          width: cacheWidth,
                          allowUpscaling: false,
                        ),
                  fit: BoxFit.cover,
                  // 文章背景的美术落点在图片底部（地平线 / 花枝 / 页边），
                  // 所以按底部对齐裁切：视口比素材矮时（阅读态、编辑态键盘顶起、
                  // 横屏或分屏）保留底部、裁掉顶部，而不是上下各裁一半。
                  alignment: Alignment.bottomCenter,
                  excludeFromSemantics: true,
                  gaplessPlayback: true,
                  frameBuilder:
                      (context, child, frame, wasSynchronouslyLoaded) =>
                          wasSynchronouslyLoaded
                          ? child
                          : AnimatedOpacity(
                              opacity: frame == null ? 0 : 1,
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOut,
                              child: child,
                            ),
                  errorBuilder: (context, error, stack) =>
                      ColoredBox(color: colors.background),
                ),
        ),
        child,
      ],
    );
  }
}
