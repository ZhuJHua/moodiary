import 'package:fast_press/fast_press.dart';
import 'package:flutter/foundation.dart' show internal, visibleForTesting;
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

export 'package:fast_press/fast_press.dart'
    show
        IrBlock,
        IrBlock_Attachment,
        IrBlock_Code,
        IrBlock_Divider,
        IrBlock_Heading,
        IrBlock_Image,
        IrBlock_List,
        IrBlock_Media,
        IrBlock_Paragraph,
        IrBlock_Quote,
        IrBlock_Table,
        IrCell,
        IrCodeToken,
        IrDividerVariant,
        IrRow,
        IrDoc,
        IrListItem,
        IrSpan;

class ExportDoc {
  final String id;
  final String fileNameSnippet;
  final DateTime time;
  final DiaryMood? mood;
  final DiaryWeather? weather;
  final Place? place;
  final List<String> tags;
  final String? categoryName;
  final List<IrBlock> blocks;

  final Set<String> unsupportedNodes;

  const ExportDoc({
    required this.id,
    required this.fileNameSnippet,
    required this.time,
    required this.blocks,
    this.mood,
    this.weather,
    this.place,
    this.tags = const [],
    this.categoryName,
    this.unsupportedNodes = const {},
  });

  IrDoc toIr(String displayTime) {
    final w = weather;
    final p = place;
    final weatherLabel = w == null ? '' : formatExportWeather(w);
    return IrDoc(
      id: id,
      time: displayTime,
      weather: weatherLabel.isEmpty ? const [] : [weatherLabel],
      position: p == null
          ? const []
          : [p.latitude.toString(), p.longitude.toString(), p.name],
      tags: tags,
      categoryName: categoryName,
      blocks: _highlightBlocks(blocks),
    );
  }
}

@internal
String formatExportWeather(DiaryWeather w) {
  final text = w.text.trim();
  final name = text.isNotEmpty
      ? text
      : ManualWeather.fromCode(w.icon)?.labelOf(l10n) ?? '';
  final temp = w.temp?.trim() ?? '';
  if (temp.isEmpty) return name;
  final formattedTemp = temp.endsWith('°') || temp.endsWith('C')
      ? temp
      : '$temp°C';
  return name.isEmpty ? formattedTemp : '$name $formattedTemp';
}

@visibleForTesting
List<IrCodeToken> highlightCodeTokens(String? language, String text) {
  final resolved = resolveCodeLanguage(language);
  if (resolved == null || text.isEmpty) return const [];

  final renderer = _CodeTokenRenderer();
  codeHighlighter.highlight(code: text, language: resolved).render(renderer);
  return renderer.finish();
}

class _CodeTokenRenderer implements HighlightRenderer {
  final List<TextStyle?> _styles = [];
  final List<IrCodeToken> _tokens = [];
  final StringBuffer _buf = StringBuffer();
  int? _color;
  bool _bold = false;
  bool _italic = false;

  @override
  void openNode(DataNode node) {
    final inherited = _styles.isEmpty ? null : _styles.last;
    _styles.add(lightCodeTheme[node.scope] ?? inherited);
  }

  @override
  void closeNode(DataNode node) {
    _styles.removeLast();
  }

  @override
  void addText(String text) {
    final style = _styles.last;
    final color = style?.color;
    final rgb = color == null ? null : color.toARGB32() & 0xFFFFFF;
    final bold = style?.fontWeight == FontWeight.bold;
    final italic = style?.fontStyle == FontStyle.italic;
    if (_buf.isNotEmpty &&
        (rgb != _color || bold != _bold || italic != _italic)) {
      _flush();
    }
    _color = rgb;
    _bold = bold;
    _italic = italic;
    _buf.write(text);
  }

  List<IrCodeToken> finish() {
    if (_buf.isNotEmpty) _flush();
    return _tokens;
  }

  void _flush() {
    _tokens.add(
      IrCodeToken(
        text: _buf.toString(),
        color: _color,
        bold: _bold,
        italic: _italic,
      ),
    );
    _buf.clear();
  }
}

List<IrBlock> _highlightBlocks(List<IrBlock> blocks) => [
  for (final block in blocks) _highlightBlock(block),
];

IrBlock _highlightBlock(IrBlock block) => switch (block) {
  IrBlock_Code(:final language, :final text, :final tokens)
      when tokens.isEmpty =>
    IrBlock.code(
      language: language,
      text: text,
      tokens: highlightCodeTokens(language, text),
    ),
  IrBlock_Quote(:final children) => IrBlock.quote(
    children: _highlightBlocks(children),
  ),
  IrBlock_List(:final ordered, :final start, :final items) => IrBlock.list(
    ordered: ordered,
    start: start,
    items: [
      for (final item in items)
        IrListItem(
          children: _highlightBlocks(item.children),
          checked: item.checked,
        ),
    ],
  ),
  IrBlock_Table(:final rows) => IrBlock.table(
    rows: [
      for (final row in rows)
        IrRow(
          cells: [
            for (final cell in row.cells)
              IrCell(
                children: _highlightBlocks(cell.children),
                colspan: cell.colspan,
                rowspan: cell.rowspan,
                align: cell.align,
                header: cell.header,
              ),
          ],
        ),
    ],
  ),
  _ => block,
};

IrSpan irSpan(
  String text, {
  bool bold = false,
  bool italic = false,
  bool strike = false,
  bool underline = false,
  bool code = false,
  bool highlight = false,
  String? href,
  String? diaryLinkId,
}) => IrSpan(
  text: text,
  bold: bold,
  italic: italic,
  strike: strike,
  underline: underline,
  code: code,
  highlight: highlight,
  href: href,
  diaryLinkId: diaryLinkId,
);

extension IrSpanX on IrSpan {
  bool get isPlain =>
      !bold &&
      !italic &&
      !strike &&
      !underline &&
      !code &&
      !highlight &&
      href == null &&
      diaryLinkId == null;
}

extension IrListX on IrBlock_List {
  bool get isTask => items.any((i) => i.checked != null);
}

extension IrDividerX on IrBlock_Divider {
  String? get visibleLabel {
    if (variant != .text) return null;
    final trimmed = label?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}

String formatByteSize(int bytes) {
  const units = ['KB', 'MB', 'GB', 'TB'];
  if (bytes < 1024) return '${bytes < 0 ? 0 : bytes} B';
  var value = bytes / 1024;
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(value < 10 ? 1 : 0)} ${units[unit]}';
}
