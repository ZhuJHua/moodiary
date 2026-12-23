import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tiptap/flutter_tiptap.dart' as ft;
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:mui/mui.dart';

void main() {
  final schema = ft.Schema.standard();
  ft.Node node(String type, [Map<String, Object?>? attrs]) =>
      schema.node(type, attrs: attrs);

  test('editor uses supplied code colors and platform highlight metrics', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final fill = resolveColorScheme(Brightness.dark, MuiAccent.blue).fill;
    final colors = buildMuiTheme(brightness: .light).colors
        .copyWith(fill: fill);
    final style = buildEditorStyle(
      colors: colors,
      brightness: Brightness.light,
    );
    expect(style.codeBackground, Color.alphaBlend(fill, colors.background));
    expect(style.codeBackground.a, 1);
    expect(style.referenceBackground, fill);
    expect(style.marks['code']!.backgroundColor, fill);
    expect(style.highlightHeight!(16.1865, 4.1006), 22);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(
      buildEditorStyle(brightness: Brightness.light).highlightHeight,
      isNull,
    );
    expect(style.marks['code']!.fontFamily, '.AppleSystemUIFontMonospaced');
    expect(style.codeBlock.fontFamily, '.AppleSystemUIFontMonospaced');
  });

  test('magnifier uses the editor palette border in both appearances', () {
    for (final brightness in Brightness.values) {
      final blue = resolveColorScheme(brightness, MuiAccent.blue);
      expect(
        buildEditorStyle(
          colors: blue,
          brightness: brightness,
        ).magnifierBorderColor,
        blue.border,
      );
      expect(
        buildEditorStyle(brightness: brightness).magnifierBorderColor,
        resolveColorScheme(brightness, MuiAccent.gray).border,
      );
    }
  });

  test('collapsed margins depend on adjacent document nodes', () {
    const font = 1.0, spacing = 1.0;
    final style = buildEditorStyle(brightness: Brightness.light);
    final body = 17 * font, gap = style.blockGap!;
    expect(gap(null, node('image')), body * .75 * spacing);
    expect(gap(node('image'), node('paragraph')), body * .75 * spacing);
    expect(gap(node('paragraph'), node('paragraph')), body * .75 * spacing);
    expect(
      gap(node('heading', {'level': 2}), node('image')),
      body * .75 * spacing,
    );
    expect(
      gap(node('paragraph'), node('heading', {'level': 2})),
      body * 1.25 * 1.4 * spacing,
    );
    expect(
      gap(node('heading', {'level': 1}), node('heading', {'level': 2})),
      body * 1.25 * .4 * spacing,
    );
    expect(gap(node('paragraph'), node('table')), body * .75 * spacing);
    expect(
      gap(node('horizontalRule', {'variant': 'text'}), node('table')),
      (13 > body * .75 ? 13 : body * .75) * spacing,
    );
    expect(gap(node('paragraph'), null), 0);
    expect(style.cellBlockGap!(node('paragraph'), node('paragraph')), 0);
    expect(
      style.cellBlockGap!(node('paragraph'), node('image')),
      body * .75 * spacing,
    );
  });
  test(
    'SF tracking does not compress fallback CJK runs at maximum font size',
    () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final style = buildEditorStyle(
        brightness: Brightness.light,
        fontScale: 1.3,
      );
      const text = 'B03 中文段落：字，Ａ。 한글𠀀 end';
      final runs = style.textRuns!(text, style.paragraph).toList();
      expect(runs.map((r) => r.$1).join(), text);
      expect(runs.first.$2.letterSpacing, lessThan(0));
      expect(runs.where((r) => r.$1.contains('中文')).single.$2.letterSpacing, 0);
      expect(runs.where((r) => r.$1.contains('𠀀')).single.$2.letterSpacing, 0);
      final code = style.paragraph.merge(style.marks['code']);
      expect(style.textRuns!('code中文', code).single.$2, code);
    },
  );
}
