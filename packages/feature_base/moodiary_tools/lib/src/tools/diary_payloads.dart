/// Only document media nodes produce media output; legacy bodies keep their
/// stored text.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show internal, visibleForTesting;
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';

import '../ops/diary_display.dart';

final RegExp _whitespace = RegExp(r'\s+');
final RegExp _lineBreak = RegExp(r'\s*\n\s*');
final RegExp _blockIndent = RegExp(r'^ {0,3}');
final RegExp _orderedStart = RegExp(r'^(\d{1,9})([.)])(?= |$)');
final RegExp _backticks = RegExp(r'`+');

Map<String, dynamic>? _decodeDoc(String content) =>
    TiptapContent.parse(content).document;

const int mcpResultChars = 100000;

const int assistantBodyChars = 20000;

const String diaryUriPrefix = 'moodiary://diary/';

/// [uri] preserves link targets; [label] keeps only their visible text.
enum DiaryLinkStyle { uri, label }

String isoUtc(DateTime time) => time.toUtc().toIso8601String();

/// Dart's ISO-8601 output for a local instant omits the offset.
String isoLocal(DateTime time) {
  final local = time.toLocal();
  final offset = local.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final absolute = offset.abs();
  final hours = absolute.inHours.toString().padLeft(2, '0');
  final minutes = (absolute.inMinutes % 60).toString().padLeft(2, '0');
  return '${local.toIso8601String()}$sign$hours:$minutes';
}

/// Cuts [text] without splitting surrogate pairs.
String truncate(String text, [int chars = mcpResultChars]) {
  if (text.length <= chars) return text;
  var end = chars - 1;
  if (end > 0 &&
      text.codeUnitAt(end - 1) >= 0xD800 &&
      text.codeUnitAt(end - 1) <= 0xDBFF) {
    end--;
  }
  return '${text.substring(0, end)}…';
}

@internal
({Object? content, bool truncated, int fullLength}) readBody(
  Diary diary,
  int bodyChars,
  String format, {
  DiaryLinkStyle linkStyle = DiaryLinkStyle.uri,
}) {
  final text = switch (format) {
    'document' => diary.content,
    'text' => diaryToText(diary, linkStyle: linkStyle),
    _ => diaryToMarkdown(diary, linkStyle: linkStyle),
  };
  final content = truncate(text, bodyChars);
  return (
    content: format == 'document' && content == text
        ? TiptapContent.parse(text).document ?? text
        : content,
    truncated: content != text,
    fullLength: text.length,
  );
}

/// Plain body: media as `[image: name]`, links as `text (href)` and mentions as
/// `label (moodiary://diary/<id>)`.
String diaryToText(
  Diary diary, {
  DiaryLinkStyle linkStyle = DiaryLinkStyle.uri,
}) => switch (DiaryType.fromValue(diary.type)) {
  DiaryType.tiptap => _tiptapToText(diary, linkStyle),
  DiaryType.markdown ||
  DiaryType.richText => MediaMarkup.forModel(diary.contentText),
};

/// Plain previews collapse whitespace and omit link targets.
String excerptOf(Diary diary, {bool renderMarkdown = false}) {
  if (renderMarkdown) return truncate(diaryToMarkdown(diary), excerptChars);
  final text = diaryToText(
    diary,
    linkStyle: DiaryLinkStyle.label,
  ).replaceAll(_whitespace, ' ');
  return truncate(text.trim(), excerptChars);
}

String? _colorHex(int? argb) => argb == null
    ? null
    : '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';

Map<String, dynamic> diarySummary(
  Diary diary, {
  required Map<String, Tag> tags,
  String? categoryName,
  bool renderMarkdown = false,
  bool includeExcerpt = true,
}) => {
  'id': diary.id,
  'time': isoUtc(diary.time),
  'timeLocal': isoLocal(diary.time),
  'lastModified': isoUtc(diary.lastModified),
  'categoryId': diary.categoryId,
  'categoryName': categoryName,
  'mood': diary.mood?.name,
  'tags': [for (final entry in resolveTagNames(diary.tagIds, tags)) entry.name],
  if (includeExcerpt)
    'excerpt': excerptOf(diary, renderMarkdown: renderMarkdown),
  'show': diary.show,
};

/// The body as Markdown. Legacy diaries return their stored text.
String diaryToMarkdown(
  Diary diary, {
  DiaryLinkStyle linkStyle = DiaryLinkStyle.uri,
}) => switch (DiaryType.fromValue(diary.type)) {
  DiaryType.tiptap => tiptapToMarkdown(diary.content, linkStyle: linkStyle),
  DiaryType.markdown => diary.content,
  DiaryType.richText => diaryToText(diary, linkStyle: linkStyle),
};

/// Descends into unknown blocks to keep their text.
@visibleForTesting
String tiptapToMarkdown(
  String content, {
  DiaryLinkStyle linkStyle = DiaryLinkStyle.uri,
}) {
  final decoded = _decodeDoc(content);
  if (decoded == null) return content;
  final out = StringBuffer();
  _blocks(decoded['content'], out, linkStyle);
  return out.toString().trim();
}

/// Mirrors the stored `contentText` but keeps link targets.
String _tiptapToText(Diary diary, DiaryLinkStyle linkStyle) {
  final decoded = _decodeDoc(diary.content);
  if (decoded == null) return MediaMarkup.forModel(diary.contentText);

  final buf = StringBuffer();
  var first = true;
  void separate() {
    if (first) {
      first = false;
    } else {
      buf.write('\n');
    }
  }

  // The parser splits an escaped label into several nodes; merge runs that
  // share a link or the URI repeats.
  final pendingText = <String>[];
  String? pendingHref;
  void flushText() {
    if (pendingText.isEmpty) return;
    buf.write(pendingText.join());
    if (linkStyle == DiaryLinkStyle.uri &&
        pendingHref != null &&
        pendingHref!.isNotEmpty) {
      buf.write(' ($pendingHref)');
    }
    pendingText.clear();
    pendingHref = null;
  }

  void walk(Object? node) {
    if (node is! Map) return;
    switch (node['type']) {
      case 'text':
        final text = node['text'];
        if (text is! String) return;
        final body = MediaMarkup.strip(text);
        if (body.isEmpty) return;
        final href = _linkHref(node['marks']);
        if (pendingText.isNotEmpty && href != pendingHref) flushText();
        pendingText.add(body);
        pendingHref = href;
      case 'hardBreak':
        flushText();
        buf.write('\n');
      case 'diaryLink':
        flushText();
        final attrs = node['attrs'];
        final id = attrs is Map ? attrs['id'] : null;
        buf.write(MediaMarkup.strip(_diaryLinkLabel(attrs)));
        if (linkStyle == DiaryLinkStyle.uri && id is String && id.isNotEmpty) {
          buf.write(' ($diaryUriPrefix$id)');
        }
      case 'horizontalRule':
        flushText();
        return;
      default:
        flushText();
        final kind = _mediaKindOf(node['type']);
        if (kind != null) {
          final name = _mediaName(node['attrs']);
          if (name.isEmpty) return;
          separate();
          buf.write(MediaMarkup.mark(kind, name));
          return;
        }
        final content = node['content'];
        if (_textblocks.contains(node['type']) || _hasTextChild(content)) {
          separate();
        }
        if (content is List) content.forEach(walk);
    }
  }

  final content = decoded['content'];
  if (content is List) content.forEach(walk);
  flushText();
  return MediaMarkup.forModel(buf.toString());
}

void _blocks(Object? nodes, StringBuffer out, DiaryLinkStyle style) {
  if (nodes is! List) return;
  for (final node in nodes) {
    if (node is! Map) continue;
    final block = _block(node, style);
    if (block == null || block.isEmpty) continue;
    if (out.isNotEmpty) out.write('\n\n');
    out.write(block);
  }
}

String? _block(Map<dynamic, dynamic> node, DiaryLinkStyle style) {
  final attrs = node['attrs'];
  switch (node['type']) {
    case 'paragraph':
      final text = _escapeBlockStarts(_inline(node['content'], style));
      return text.trim().isEmpty ? null : text;
    case 'heading':
      final raw = attrs is Map ? attrs['level'] : null;
      final level = raw is int ? raw.clamp(1, 6) : 1;
      final text = _inline(node['content'], style).trim();
      return text.isEmpty ? null : '${'#' * level} $text';
    case 'codeBlock':
      final language = attrs is Map && attrs['language'] is String
          ? attrs['language'] as String
          : '';
      final body = _plainInline(node['content']);
      var fenceLength = 3;
      for (final match in _backticks.allMatches(body)) {
        if (match.group(0)!.length >= fenceLength) {
          fenceLength = match.group(0)!.length + 1;
        }
      }
      final fence = '`' * fenceLength;
      return '$fence$language\n$body\n$fence';
    case 'blockquote':
      final inner = StringBuffer();
      _blocks(node['content'], inner, style);
      final text = inner.toString().trim();
      if (text.isEmpty) return null;
      return [
        for (final line in text.split('\n')) line.isEmpty ? '>' : '> $line',
      ].join('\n');
    case 'bulletList':
      return _list(node['content'], style, ordered: false);
    case 'orderedList':
      final start = attrs is Map && attrs['start'] is int
          ? attrs['start'] as int
          : 1;
      return _list(node['content'], style, ordered: true, start: start);
    case 'taskList':
      return _listLines(
        node['content'],
        style,
        itemType: 'taskItem',
        marker: (_, item) {
          final itemAttrs = item['attrs'];
          return itemAttrs is Map && itemAttrs['checked'] == true
              ? '- [x]'
              : '- [ ]';
        },
      );
    case 'table':
      return _table(node['content'], style);
    case 'horizontalRule':
      return '---';
    case 'image' || 'video' || 'audio' || 'attachment':
      return _media(node['type'], attrs);
    default:
      final inner = StringBuffer();
      _blocks(node['content'], inner, style);
      return inner.isEmpty ? null : inner.toString();
  }
}

String? _list(
  Object? items,
  DiaryLinkStyle style, {
  required bool ordered,
  int start = 1,
}) => _listLines(
  items,
  style,
  itemType: 'listItem',
  marker: (index, _) => ordered ? '${start + index}.' : '-',
);

/// Nested blocks are indented two spaces under the marker.
String? _listLines(
  Object? items,
  DiaryLinkStyle style, {
  required String itemType,
  required String Function(int index, Map<dynamic, dynamic> item) marker,
}) {
  if (items is! List) return null;
  final lines = <String>[];
  var index = 0;
  for (final item in items) {
    if (item is! Map || item['type'] != itemType) continue;
    final inner = StringBuffer();
    _blocks(item['content'], inner, style);
    final text = inner.toString().trim();
    if (text.isEmpty) continue;
    final attrs = item['attrs'];
    final depth = attrs is Map ? attrs['depth'] : null;
    final indent = depth is int && depth > 0 ? '  ' * depth : '';
    final body = text.split('\n');
    lines.add('$indent${marker(index, item)} ${body.first}');
    for (final line in body.skip(1)) {
      lines.add(line.isEmpty ? '' : '$indent  $line');
    }
    index++;
  }
  return lines.isEmpty ? null : lines.join('\n');
}

/// GFM table: rows are padded to the width of the first one, the header.
String? _table(Object? rows, DiaryLinkStyle style) {
  if (rows is! List) return null;
  final rendered = <List<String>>[];
  for (final row in rows) {
    if (row is! Map || row['type'] != 'tableRow') continue;
    final cells = <String>[];
    final content = row['content'];
    if (content is List) {
      for (final cell in content) {
        if (cell is! Map) continue;
        final type = cell['type'];
        if (type != 'tableCell' && type != 'tableHeader') continue;
        cells.add(_tableCell(cell['content'], style));
      }
    }
    if (cells.isNotEmpty) rendered.add(cells);
  }
  if (rendered.isEmpty) return null;
  final header = rendered.first;

  final out = StringBuffer();
  void line(List<String> cells) {
    out.write('| ${cells.join(' | ')} |');
  }

  line(header);
  out.write('\n');
  line([for (final _ in header) '---']);
  for (final row in rendered.skip(1)) {
    final cells = row.take(header.length).toList();
    while (cells.length < header.length) {
      cells.add('');
    }
    out.write('\n');
    line(cells);
  }
  return out.toString();
}

/// GFM cells are inline only, so blocks are flattened.
String _tableCell(Object? content, DiaryLinkStyle style) {
  if (content is! List) return '';
  final parts = <String>[];
  for (final block in content) {
    if (block is! Map) continue;
    final text = _inline(
      block['content'],
      style,
    ).replaceAll(_lineBreak, ' ').trim();
    if (text.isNotEmpty) parts.add(text);
  }
  return parts.join(' ');
}

String? _media(Object? type, Object? attrs) {
  if (attrs is! Map) return null;
  final src = attrs['src'];
  if (src is! String || src.isEmpty) return null;
  final name = attrs['name'];
  final label = _escapeMarkdown(name is String && name.isNotEmpty ? name : src);
  return type == 'attachment' ? '[$label]($src)' : '![$label]($src)';
}

String _inline(Object? nodes, DiaryLinkStyle style) {
  final buf = StringBuffer();
  if (nodes is! List) return '';

  // Merge adjacent text nodes with identical marks into one run.
  final run = <Map<dynamic, dynamic>>[];
  List<dynamic>? runMarks;
  String? runSignature;
  void flushRun() {
    if (run.isEmpty) return;
    buf.write(
      _marked({
        'type': 'text',
        'text': run.map((node) => node['text'] as String).join(),
        'marks': ?runMarks,
      }),
    );
    run.clear();
    runMarks = null;
    runSignature = null;
  }

  for (final node in nodes) {
    if (node is! Map) continue;
    if (node['type'] == 'text' && node['text'] is String) {
      final marks = node['marks'];
      final signature = jsonEncode(marks);
      if (run.isNotEmpty && signature != runSignature) flushRun();
      runSignature = signature;
      runMarks = marks is List ? marks : null;
      run.add(node);
      continue;
    }
    flushRun();
    switch (node['type']) {
      case 'hardBreak':
        buf.write('  \n');
      case 'diaryLink':
        buf.write(_diaryLink(node['attrs'], style));
      case 'image' || 'video' || 'audio' || 'attachment':
        buf.write(_media(node['type'], node['attrs']) ?? '');
      default:
        buf.write(_inline(node['content'], style));
    }
  }
  flushRun();
  return buf.toString();
}

String _diaryLink(Object? attrs, DiaryLinkStyle style) {
  final id = attrs is Map ? attrs['id'] : null;
  final label = attrs is Map ? attrs['label'] : null;
  final raw = label is String && label.isNotEmpty ? label : '$id';
  final text = _escapeMarkdown(raw);
  if (style == DiaryLinkStyle.label || id is! String || id.isEmpty) {
    return text;
  }
  return '[$text]($diaryUriPrefix$id)';
}

String _marked(Map<dynamic, dynamic> node) {
  final raw = node['text'];
  if (raw is! String || raw.isEmpty) return '';
  final marks = node['marks'];
  var bold = false;
  var italic = false;
  var code = false;
  var strike = false;
  var highlight = false;
  var underline = false;
  String? href;
  if (marks is List) {
    for (final mark in marks) {
      if (mark is! Map) continue;
      switch (mark['type']) {
        case 'bold' || 'strong':
          bold = true;
        case 'italic' || 'em':
          italic = true;
        case 'code':
          code = true;
        case 'strike':
          strike = true;
        case 'highlight':
          highlight = true;
        case 'underline':
          underline = true;
        case 'link':
          final attrs = mark['attrs'];
          if (attrs is Map && attrs['href'] is String) {
            href = attrs['href'] as String;
          }
      }
    }
  }
  var text = code ? _codeSpan(raw) : _escapeMarkdown(raw, highlight: highlight);
  if (bold) text = '**$text**';
  if (italic) text = '*$text*';
  if (strike) text = '~~$text~~';
  if (highlight) text = '==$text==';
  if (underline) text = '<u>$text</u>';
  if (href != null && href.isNotEmpty) text = '[$text]($href)';
  return text;
}

/// ASCII punctuation escaped for literal CommonMark/GFM text runs.
const Set<String> _markdownSyntaxChars = {
  '\\',
  '`',
  '*',
  '_',
  '~',
  '=',
  '[',
  ']',
  '|',
  '#',
  '<',
  '>',
};

/// `=` stays unescaped in highlights; a literal `==` can't be represented.
String _escapeMarkdown(String text, {bool highlight = false}) {
  final buf = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    if (_markdownSyntaxChars.contains(char) && !(highlight && char == '=')) {
      buf.write(r'\');
    }
    buf.write(char);
  }
  return buf.toString();
}

/// `-`, `+` and `1.` only matter at the start of a line.
String _escapeBlockStarts(String text) =>
    text.split('\n').map(_escapeBlockStart).join('\n');

String _escapeBlockStart(String line) {
  final lead = _blockIndent.firstMatch(line)!.group(0)!;
  final rest = line.substring(lead.length);
  if (rest.isEmpty) return line;
  if ((rest[0] == '-' || rest[0] == '+') &&
      (rest.length == 1 || rest[1] == ' ')) {
    return '$lead\\$rest';
  }
  // Three or more dashes would become a thematic break.
  if (rest.length >= 3 && rest.startsWith('---')) return '$lead\\$rest';
  final ordered = _orderedStart.firstMatch(rest);
  if (ordered != null) {
    return '$lead${ordered[1]}\\${rest.substring(ordered[1]!.length)}';
  }
  return line;
}

/// The fence must be longer than any backtick run inside.
String _codeSpan(String text) {
  var longest = 0;
  for (final match in _backticks.allMatches(text)) {
    if (match.group(0)!.length > longest) longest = match.group(0)!.length;
  }
  final fence = '`' * (longest + 1);
  final body = text.startsWith('`') || text.endsWith('`') ? ' $text ' : text;
  return '$fence$body$fence';
}

String? _linkHref(Object? marks) {
  if (marks is! List) return null;
  String? href;
  for (final mark in marks) {
    if (mark is! Map || mark['type'] != 'link') continue;
    final attrs = mark['attrs'];
    if (attrs is Map && attrs['href'] is String) href = attrs['href'] as String;
  }
  return href;
}

/// The visible label of a diary mention; the id is the fallback.
String _diaryLinkLabel(Object? attrs) {
  if (attrs is! Map) return '';
  final label = attrs['label'];
  if (label is String && label.isNotEmpty) return label;
  final id = attrs['id'];
  return id is String ? id : '';
}

const Map<String, MediaKind> _mediaKinds = {
  'image': MediaKind.image,
  'video': MediaKind.video,
  'audio': MediaKind.audio,
  'attachment': MediaKind.attachment,
};

MediaKind? _mediaKindOf(Object? type) =>
    type is String ? _mediaKinds[type] : null;

String _mediaName(Object? attrs) {
  if (attrs is! Map) return '';
  final name = attrs['name'];
  return name is String ? MediaMarkup.sanitizeName(name) : '';
}

const Set<String> _textblocks = {'paragraph', 'heading', 'codeBlock'};

bool _hasTextChild(Object? content) =>
    content is List &&
    content.any((child) => child is Map && child['type'] == 'text');

String _plainInline(Object? nodes) {
  final buf = StringBuffer();
  if (nodes is! List) return '';
  for (final node in nodes) {
    if (node is! Map) continue;
    final text = node['text'];
    if (text is String) buf.write(text);
    buf.write(_plainInline(node['content']));
  }
  return buf.toString();
}

Map<String, dynamic> categoryInfo(Category category, {int? diaryCount}) => {
  'id': category.id,
  'name': category.categoryName,
  'color': category.color,
  'colorHex': _colorHex(category.color),
  'lastModified': isoUtc(category.lastModified),
  'diaries': diaryCount,
};
