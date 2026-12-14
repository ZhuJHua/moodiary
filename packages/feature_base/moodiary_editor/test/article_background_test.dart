import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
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
}
