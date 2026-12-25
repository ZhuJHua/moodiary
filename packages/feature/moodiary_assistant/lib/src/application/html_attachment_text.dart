import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

const _stripSelector =
    'head, script, style, noscript, template, svg, canvas, iframe, '
    'nav, footer, form, dialog, button, [aria-hidden="true"], '
    'details.toc-inline';

final _spaceRe = RegExp(r'\s+');
final _edgeBlankRe = RegExp(r'^(?:[ \t]*\n)+|(?:\n[ \t]*)+$');
final _codeLangRe = RegExp(r'^[A-Za-z0-9_+#.-]+$');
const _headingAnchors = {'', '#', '¶', '§'};

bool _isContainer(String tag) => switch (tag) {
  'address' || 'article' || 'aside' || 'body' || 'dd' || 'details' => true,
  'div' || 'dl' || 'dt' || 'figcaption' || 'figure' || 'header' => true,
  'html' || 'main' || 'p' || 'section' || 'summary' => true,
  _ => false,
};

/// Extracts readable Markdown/text from a saved HTML document.
///
/// Falls back to [raw] when parsing yields no readable content.
String extractHtmlAttachmentText(String raw) {
  final doc = html_parser.parse(raw);
  final title = _inlineSpace(doc.querySelector('title')?.text ?? '');
  _prune(doc);

  final main = doc.querySelector('main');
  final articles = main?.querySelectorAll('article');
  final root =
      (articles != null && articles.length == 1 ? articles.single : main) ??
      doc.querySelector('article') ??
      doc.body ??
      doc.documentElement;

  var rendered = root == null ? (body: '', firstH1: null) : _render(root);
  if (rendered.body.isEmpty && root != doc.body && doc.body != null) {
    rendered = _render(doc.body!);
  }

  final addTitle =
      title.isNotEmpty &&
      rendered.firstH1?.toLowerCase() != title.toLowerCase();
  final combined = addTitle
      ? (rendered.body.isEmpty ? '# $title' : '# $title\n\n${rendered.body}')
      : rendered.body;
  return combined.isEmpty ? raw : combined;
}

void _prune(dom.Document doc) {
  for (final el in doc.querySelectorAll(_stripSelector)) {
    el.remove();
  }
  for (final fig in doc.querySelectorAll('figure')) {
    if (fig.querySelector('pre') != null) {
      fig.querySelectorAll('figcaption').forEach((c) => c.remove());
    }
  }
  for (final aside in doc.querySelectorAll('aside')) {
    if (!aside.attributes.containsKey('data-callout') &&
        !_hasAncestor(aside, 'article')) {
      aside.remove();
    }
  }
  for (final a in doc.querySelectorAll('h1 a, h2 a, h3 a, h4 a, h5 a, h6 a')) {
    if (_headingAnchors.contains(a.text.trim())) a.remove();
  }
}

bool _hasAncestor(dom.Element el, String tag) {
  for (var p = el.parent; p != null; p = p.parent) {
    if (p.localName == tag) return true;
  }
  return false;
}

({String body, String? firstH1}) _render(dom.Element root) {
  final blocks = <String>[];
  String? firstH1;
  _collect(root.nodes, blocks, onH1: (h1) => firstH1 ??= h1);
  return (body: blocks.join('\n\n'), firstH1: firstH1);
}

void _collect(
  Iterable<dom.Node> nodes,
  List<String> out, {
  void Function(String)? onH1,
}) {
  final inline = StringBuffer();
  void flush() {
    final text = inline
        .toString()
        .split('\n')
        .map(_inlineSpace)
        .where((l) => l.isNotEmpty)
        .join('\n');
    inline.clear();
    if (text.isNotEmpty) out.add(text);
  }

  for (final node in nodes) {
    if (node is dom.Text) {
      inline.write(node.text.replaceAll(_spaceRe, ' '));
      continue;
    }
    if (node is! dom.Element) continue;
    final tag = node.localName ?? '';
    final level = tag.length == 2 && tag[0] == 'h'
        ? int.tryParse(tag[1])
        : null;
    if (level != null && level >= 1 && level <= 6) {
      flush();
      final text = _inlineSpace(_inlineOf(node));
      if (text.isNotEmpty) {
        if (level == 1) onH1?.call(text);
        out.add('${'#' * level} $text');
      }
      continue;
    }
    switch (tag) {
      case 'pre':
        flush();
        final block = _renderPre(node);
        if (block.isNotEmpty) out.add(block);
      case 'hr':
        flush();
        out.add('---');
      case 'blockquote':
        flush();
        final inner = <String>[];
        _collect(node.nodes, inner);
        if (inner.isNotEmpty) {
          out.add(
            inner
                .join('\n\n')
                .split('\n')
                .map((l) => l.isEmpty ? '>' : '> $l')
                .join('\n'),
          );
        }
      case 'ul' || 'ol':
        flush();
        final lines = <String>[];
        _collectList(node, 0, lines);
        if (lines.isNotEmpty) out.add(lines.join('\n'));
      case 'table':
        flush();
        final block = _renderTable(node);
        if (block.isNotEmpty) out.add(block);
      case final t when _isContainer(t):
        flush();
        _collect(node.nodes, out, onH1: onH1);
      default:
        _writeInline(node, inline);
    }
  }
  flush();
}

String _renderPre(dom.Element pre) {
  final buf = StringBuffer();
  var needNl = false, endsNl = false;
  void write(String s) {
    if (s.isEmpty) return;
    buf.write(s);
    endsNl = s.endsWith('\n');
  }

  void walk(dom.NodeList nodes) {
    for (final n in nodes) {
      if (n is dom.Text) {
        write(n.text);
        if (n.text.contains('\n')) needNl = false;
      } else if (n is dom.Element) {
        final t = n.localName;
        if (t == 'br') {
          write('\n');
          needNl = false;
        } else if (t == 'div' ||
            t == 'p' ||
            (t == 'span' &&
                (n.classes.contains('line') ||
                    n.classes.contains('code-line') ||
                    n.attributes.containsKey('data-line')))) {
          if (needNl) write('\n');
          final before = buf.length;
          walk(n.nodes);
          needNl = buf.length == before || !endsNl;
        } else {
          walk(n.nodes);
        }
      }
    }
  }

  walk(pre.nodes);
  final code = buf
      .toString()
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .replaceAll(_edgeBlankRe, '');
  if (code.trim().isEmpty) return '';
  var fence = '```';
  while (code.contains(fence)) {
    fence = '$fence`';
  }
  return '$fence${_codeLang(pre)}\n$code\n$fence';
}

String _codeLang(dom.Element pre) {
  for (final el in [
    pre,
    ...pre.children.where((c) => c.localName == 'code'),
    if (pre.parent case final p?
        when p.localName == 'figure' || p.localName == 'div')
      p,
    if (pre.parent?.parent case final gp? when gp.localName == 'figure') gp,
  ]) {
    final attr = (el.attributes['data-language'] ?? el.attributes['data-lang'])
        ?.trim();
    if (attr != null && _codeLangRe.hasMatch(attr)) return attr;
    for (final cls in el.classes) {
      final lang = cls.startsWith('language-')
          ? cls.substring(9)
          : cls.startsWith('lang-')
          ? cls.substring(5)
          : '';
      if (_codeLangRe.hasMatch(lang)) return lang;
    }
  }
  return '';
}

void _collectList(dom.Element list, int depth, List<String> lines) {
  final ordered = list.localName == 'ol';
  var index = ordered ? (int.tryParse(list.attributes['start'] ?? '') ?? 1) : 0;
  final indent = '  ' * depth;
  for (final child in list.children) {
    final tag = child.localName;
    if (tag == 'ul' || tag == 'ol') {
      _collectList(child, depth + 1, lines);
      continue;
    }
    if (tag != 'li') continue;
    final marker = ordered ? '${index++}. ' : '- ';
    final cont = '$indent${' ' * marker.length}';
    final chunk = <dom.Node>[];
    var emitted = false;
    void flushChunk() {
      if (chunk.isEmpty) return;
      final blocks = <String>[];
      _collect(chunk, blocks);
      chunk.clear();
      for (final line in blocks.join('\n\n').split('\n')) {
        if (blocks.isEmpty) break;
        lines.add(
          !emitted ? '$indent$marker$line' : (line.isEmpty ? '' : '$cont$line'),
        );
        emitted = true;
      }
    }

    for (final node in child.nodes) {
      if (node is dom.Element &&
          (node.localName == 'ul' || node.localName == 'ol')) {
        flushChunk();
        _collectList(node, depth + 1, lines);
      } else {
        chunk.add(node);
      }
    }
    flushChunk();
  }
}

String _renderTable(dom.Element table) {
  final rows = <List<String>>[];
  void walk(dom.Element container) {
    for (final c in container.children) {
      if (c.localName == 'tr') {
        final cells = [
          for (final td in c.children)
            if (td.localName == 'th' || td.localName == 'td')
              _inlineSpace(_inlineOf(td)).replaceAll('|', r'\|'),
        ];
        if (cells.isNotEmpty) rows.add(cells);
      } else if (c.localName == 'thead' ||
          c.localName == 'tbody' ||
          c.localName == 'tfoot') {
        walk(c);
      }
    }
  }

  walk(table);
  if (rows.isEmpty) return '';
  final cols = rows.fold(0, (m, r) => r.length > m ? r.length : m);
  return [
    for (var i = 0; i < rows.length; i++) ...[
      '| ${[for (var c = 0; c < cols; c++) c < rows[i].length ? rows[i][c] : ''].join(' | ')} |',
      if (i == 0) '| ${List.filled(cols, '---').join(' | ')} |',
    ],
  ].join('\n');
}

String _inlineOf(dom.Element el) {
  final buf = StringBuffer();
  for (final n in el.nodes) {
    _writeInline(n, buf);
  }
  return buf.toString();
}

void _writeInline(dom.Node node, StringBuffer buf) {
  if (node is dom.Text) {
    buf.write(node.text.replaceAll(_spaceRe, ' '));
    return;
  }
  if (node is! dom.Element) return;
  if (node.localName == 'br') {
    buf.write('\n');
    return;
  }
  if (node.localName == 'code') {
    final text = _inlineSpace(node.text);
    if (text.isEmpty) return;
    var ticks = '`';
    while (text.contains(ticks)) {
      ticks = '$ticks`';
    }
    buf.write(
      text.startsWith('`') || text.endsWith('`')
          ? '$ticks $text $ticks'
          : '$ticks$text$ticks',
    );
    return;
  }
  final wrap = _isContainer(node.localName ?? '');
  if (wrap) buf.write(' ');
  for (final n in node.nodes) {
    _writeInline(n, buf);
  }
  if (wrap) buf.write(' ');
}

String _inlineSpace(String text) => text.replaceAll(_spaceRe, ' ').trim();
