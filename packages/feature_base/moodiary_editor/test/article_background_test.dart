import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

/// 单色素材：用来在像素层面证明「画面上没有压任何颜色层」。
class _SolidImage extends ImageProvider<_SolidImage> {
  const _SolidImage();

  /// 刻意选一个和两种主题底色都不接近的蓝色。
  static const Color color = Color(0xFF336699);

  static final ui.Image _image = () {
    final recorder = ui.PictureRecorder();
    ui.Canvas(
      recorder,
    ).drawRect(const ui.Rect.fromLTWH(0, 0, 8, 8), ui.Paint()..color = color);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(8, 8);
    picture.dispose();
    return image;
  }();

  @override
  Future<_SolidImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _SolidImage key,
    ImageDecoderCallback decode,
  ) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _image)));

  @override
  bool operator ==(Object other) => other is _SolidImage;

  @override
  int get hashCode => 0;
}

/// 上半红、下半绿的 100×100 素材：用来在像素层面证明「裁的是顶部」。
class _TwoToneImage extends ImageProvider<_TwoToneImage> {
  const _TwoToneImage();

  static const Color top = Color(0xFFFF0000);
  static const Color bottom = Color(0xFF00FF00);

  static final ui.Image _image = () {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, 100, 50),
      ui.Paint()..color = top,
    );
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 50, 100, 50),
      ui.Paint()..color = bottom,
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(100, 100);
    picture.dispose();
    return image;
  }();

  @override
  Future<_TwoToneImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _TwoToneImage key,
    ImageDecoderCallback decode,
  ) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _image)));

  @override
  bool operator ==(Object other) => other is _TwoToneImage;

  @override
  int get hashCode => 2;
}

class _BrokenImage extends ImageProvider<_BrokenImage> {
  const _BrokenImage();

  @override
  Future<_BrokenImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _BrokenImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    Future<ImageInfo>.error(Exception('asset unavailable')),
  );

  @override
  bool operator ==(Object other) => other is _BrokenImage;

  @override
  int get hashCode => 1;
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _count = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _count++),
    child: Text('count: $_count'),
  );
}

Widget _app(Widget child, {Brightness brightness = Brightness.light}) {
  return ProviderScope(
    retry: (_, _) => null,
    child: TranslationProvider(
      child: MuiTestApp(
        brightness: brightness,
        home: MScaffold(body: child),
      ),
    ),
  );
}

Widget _framed(Key key, Widget child, {double width = 100, double? height}) {
  return _app(
    Center(
      child: SizedBox(
        width: width,
        height: height,
        child: RepaintBoundary(key: key, child: child),
      ),
    ),
  );
}

/// 读回 RepaintBoundary 的原始像素，并给出取色器。
Future<({int width, int height, Color Function(int x, int y) at})> _pixels(
  WidgetTester tester,
  GlobalKey key,
) async {
  final pixels = (await tester.runAsync(() async {
    final layer =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await layer.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!;
  }))!;
  final width = key.currentContext!.size!.width.round();
  final height = key.currentContext!.size!.height.round();
  Color at(int x, int y) {
    final offset = (y * width + x) * 4;
    return Color.fromARGB(
      pixels.getUint8(offset + 3),
      pixels.getUint8(offset),
      pixels.getUint8(offset + 1),
      pixels.getUint8(offset + 2),
    );
  }

  return (width: width, height: height, at: at);
}

void main() {
  testWidgets('素材像素原样显示：浅色与深色主题都不叠任何颜色层', (tester) async {
    for (final brightness in Brightness.values) {
      final key = GlobalKey();
      await tester.pumpWidget(
        _framed(
          key,
          const ArticleBackgroundLayer(
            background: ArticleBackground(
              image: _SolidImage(),
              child: SizedBox.shrink(),
            ),
            child: SizedBox.shrink(),
          ),
          height: 60,
        ),
      );
      await tester.pumpAndSettle();

      final shot = await _pixels(tester, key);
      // 如果恢复成「主题底色 × 不透明度」的遮罩，中心像素必然被拉向主题底色，
      // 这里的等值断言就会失败——这就是「只显示背景本身」的回归守卫。
      for (final (x, y) in [(10, 10), (50, 30), (90, 50)]) {
        expect(
          shot.at(x, y),
          _SolidImage.color,
          reason: '亮度 $brightness 下 ($x,$y) 被叠了颜色',
        );
      }
    }
  });

  testWidgets('素材缺失时只留主题底色，正文照常可读', (tester) async {
    await tester.pumpWidget(
      _app(
        const ArticleBackgroundLayer(
          background: ArticleBackground(
            image: _BrokenImage(),
            child: SizedBox.shrink(),
          ),
          child: Text('fallback text'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('fallback text'), findsOneWidget);
    final colors = MuiTheme.of(tester.element(find.text('fallback text')))
        .colors;
    expect(
      tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .where((box) => box.color == colors.background),
      isNotEmpty,
    );
  });

  testWidgets('没有背景时不画图，只留主题底色', (tester) async {
    await tester.pumpWidget(
      _app(
        const ArticleBackgroundLayer(
          background: null,
          child: Text('plain text'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('plain text'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    final colors = MuiTheme.of(tester.element(find.text('plain text'))).colors;
    expect(
      tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .where((box) => box.color == colors.background),
      isNotEmpty,
    );
  });

  testWidgets('换背景不重建正文：子树的 State 保留', (tester) async {
    await tester.pumpWidget(
      _app(
        const ArticleBackground(
          image: null,
          child: ArticleBackgroundLayer(background: null, child: _Counter()),
        ),
      ),
    );
    await tester.tap(find.text('count: 0'));
    await tester.pump();

    await tester.pumpWidget(
      _app(
        const ArticleBackground(
          image: _SolidImage(),
          child: ArticleBackgroundLayer(
            background: ArticleBackground(
              image: _SolidImage(),
              child: SizedBox.shrink(),
            ),
            child: _Counter(),
          ),
        ),
      ),
    );
    await tester.pump();

    // 换了预设但正文仍是同一个 Element：计数器保持 1，撤销栈 / 滚动位置同理。
    expect(find.text('count: 1'), findsOneWidget);
  });

  testWidgets('ArticleBackground 向下传递，未提供时为 null', (tester) async {
    ArticleBackground? seen;
    Widget probe() => Builder(
      builder: (context) {
        seen = ArticleBackground.maybeOf(context);
        return const SizedBox.shrink();
      },
    );

    await tester.pumpWidget(_app(probe()));
    expect(seen, isNull);

    await tester.pumpWidget(
      _app(ArticleBackground(image: const _SolidImage(), child: probe())),
    );
    expect(seen?.image, const _SolidImage());
  });

  testWidgets('视口比素材矮时保留底部、裁掉顶部（像素证明）', (tester) async {
    Future<(Color, Color)> sample(double height) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _framed(
          key,
          const ArticleBackgroundLayer(
            background: ArticleBackground(
              image: _TwoToneImage(),
              child: SizedBox.shrink(),
            ),
            child: SizedBox.shrink(),
          ),
          height: height,
        ),
      );
      await tester.pumpAndSettle();

      final shot = await _pixels(tester, key);
      // 取行内靠中间、远离边缘的像素，避开重采样与抗锯齿。
      return (shot.at(50, 2), shot.at(50, shot.height - 3));
    }

    // 无裁切：整张素材都在，上红下绿——同时验证像素采样方向没搞反。
    final (fullTop, fullBottom) = await sample(100);
    expect(fullTop, _TwoToneImage.top);
    expect(fullBottom, _TwoToneImage.bottom);

    // 视口更矮（阅读态 / 键盘顶起 / 横屏）：底部对齐裁切，只剩下半部分。
    // 若是居中对齐（旧行为），顶部会露出上半的红，这个断言就会失败。
    for (final height in [40.0, 24.0]) {
      final (top, bottom) = await sample(height);
      expect(top, _TwoToneImage.bottom, reason: '高度 $height 时顶部必须已裁掉');
      expect(bottom, _TwoToneImage.bottom, reason: '高度 $height 时底部必须保留');
    }
  });
}
