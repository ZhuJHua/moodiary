import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

/// 不依赖任何素材的解码器：背景层只关心「有没有画上」。
class _PaintedImage extends ImageProvider<_PaintedImage> {
  const _PaintedImage();

  static final ui.Image _pixel = () {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 4, 4),
      ui.Paint()..color = const ui.Color(0xFF336699),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(4, 4);
    picture.dispose();
    return image;
  }();

  @override
  Future<_PaintedImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _PaintedImage key,
    ImageDecoderCallback decode,
  ) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _pixel)));

  @override
  bool operator ==(Object other) => other is _PaintedImage;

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

void main() {
  testWidgets('背景图铺在正文之下，遮罩就是主题底色', (tester) async {
    await tester.pumpWidget(
      _app(
        const ArticleBackgroundLayer(
          background: ArticleBackground(
            image: _PaintedImage(),
            scrim: .84,
            child: SizedBox.shrink(),
          ),
          child: Text('body text'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('body text'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    // 遮罩 = 主题底色 × 预设不透明度，正文颜色因此保持主题既有对比度。
    final colors = MuiTheme.of(tester.element(find.text('body text'))).colors;
    final scrim = colors.background.withValues(alpha: .84);
    expect(
      tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .where((box) => box.color == scrim),
      isNotEmpty,
    );
  });

  testWidgets('素材缺失时只留主题底色，正文照常可读', (tester) async {
    await tester.pumpWidget(
      _app(
        const ArticleBackgroundLayer(
          background: ArticleBackground(
            image: _BrokenImage(),
            scrim: .78,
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
          image: _PaintedImage(),
          child: ArticleBackgroundLayer(
            background: ArticleBackground(
              image: _PaintedImage(),
              scrim: .8,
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
    Widget probe() => Builder(
      builder: (context) =>
          Text('scrim: ${ArticleBackground.maybeOf(context)?.scrim}'),
    );

    await tester.pumpWidget(_app(probe()));
    expect(find.text('scrim: null'), findsOneWidget);

    await tester.pumpWidget(
      _app(
        ArticleBackground(
          image: const _PaintedImage(),
          scrim: .78,
          child: probe(),
        ),
      ),
    );
    expect(find.text('scrim: 0.78'), findsOneWidget);
  });

  testWidgets('视口比素材矮时保留底部、裁掉顶部（像素证明）', (tester) async {
    final boundary = GlobalKey();

    Future<(Color, Color)> sample(double height) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: 100,
              height: height,
              child: RepaintBoundary(
                key: boundary,
                child: const ArticleBackgroundLayer(
                  background: ArticleBackground(
                    image: _TwoToneImage(),
                    scrim: 0,
                    child: SizedBox.shrink(),
                  ),
                  child: SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pixels = (await tester.runAsync(() async {
        final layer =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await layer.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!;
      }))!;
      const width = 100;
      Color at(int x, int y) {
        final offset = (y * width + x) * 4;
        return Color.fromARGB(
          pixels.getUint8(offset + 3),
          pixels.getUint8(offset),
          pixels.getUint8(offset + 1),
          pixels.getUint8(offset + 2),
        );
      }

      // 取行内靠中间、远离边缘的像素，避开重采样与抗锯齿。
      return (at(50, 2), at(50, height.round() - 3));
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
