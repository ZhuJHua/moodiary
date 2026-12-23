part of '../model.dart';

final _headingRule = RegExp(r'^(#{1,6}|＃{1,6})\s$');
final _ruleWhitespace = RegExp(r'\s');
final _ruleWord = RegExp(r'[A-Za-z0-9_]');
final _codeFenceRule = RegExp(r'^(?:```|~~~|···)[a-z]*$');
final _orderedListRule = RegExp(r'^([0-9０-９]+)[．.]\s$');
final _taskListRule = RegExp(r'^\s*(\[([ xX])?\])\s$');
final _prefixedTaskListRule = RegExp(r'^\s*[-+*]\s+(\[([ xX])?\])\s$');
final _linkInputRule = RegExp(
  r'\[([^\[\]\n\ufffc]+)\]\(((?:[^()\s\ufffc]|\([^()\s\ufffc]*\))+)\)$',
);
final _backtickCodeRule = RegExp(r'^```([a-z]+)?[\s\n]$');
final _tildeCodeRule = RegExp(r'^~~~([a-z]+)?[\s\n]$');
final _middleDotCodeRule = RegExp(r'^···([a-z]+)?[\s\n]$');
final _horizontalRulePattern = RegExp(r'^(?:---|—-|___\s|\*\*\*\s)$');
final _wideHorizontalRule = RegExp(r'^(?:—{3,}|－{3,})$');
final _bulletListRule = RegExp(r'^\s*([-+*])\s$');
final _wideBulletListRule = RegExp(r'^\s*[－＊·•]\s$');
final _wideTaskListRule = RegExp(r'^\s*(?:【\s?】|「」)\s$');
final _blockquoteRule = RegExp(r'^\s*>\s$');
final _wideBlockquoteRule = RegExp(r'^\s*[》＞]\s$');
final _inlineMarkRules = [
  for (final (delimiter, names, relaxed) in const [
    ('***', ['bold', 'italic'], true),
    ('___', ['bold', 'italic'], false),
    ('**', ['bold'], true),
    ('__', ['bold'], false),
    ('~~', ['strike'], true),
    ('==', ['highlight'], true),
    ('*', ['italic'], true),
    ('_', ['italic'], false),
    ('`', ['code'], false),
  ])
    (
      delimiter,
      names,
      relaxed,
      RegExp(
        '${RegExp.escape(delimiter)}([^${RegExp.escape(delimiter[0])}\\n]+?)${RegExp.escape(delimiter)}\$',
      ),
    ),
];

bool _excludes(Schema schema, Mark mark, String name) {
  final excludes = schema.marks[mark.type]?.excludes;
  return mark.type != name &&
      excludes != null &&
      (excludes.contains('*') || excludes.contains(name));
}

// Snapshot only the rule steps, excluding the insertion that triggered it.
void Function() _captureRule(Transaction tr, int blockIndex) {
  final typed = tr.doc, selection = tr.selection, marks = tr.storedMarks;
  final mapFrom = tr.mapping.maps.length, stepFrom = tr._steps.length;
  return () {
    final blocks = tr._stepBlocks
        .skip(stepFrom)
        .fold<BlockRange?>(null, _combineBlocks);
    tr._inputRuleUndo = _InputRuleUndo(
      typed,
      selection,
      marks,
      blocks ?? BlockRange(blockIndex, blockIndex + 1, blockIndex + 1),
      Mapping(tr.mapping.maps.skip(mapFrom)),
    );
    tr.setMeta('inputRule', true);
  };
}

extension _InputRulesHelpers on EditorCommands {
  void _insertText(
    EditorState state,
    Transaction tr,
    String text, {
    required bool committed,
    bool wrapSelection = false,
    Object? composition,
  }) {
    if (text.isEmpty && state.selection.empty) return;
    if (wrapSelection &&
        committed &&
        composition == null &&
        text == '`' &&
        state.selection is TextSelection &&
        !state.selection.empty &&
        _wrapCode(state, tr)) {
      return;
    }
    if (text.isNotEmpty && _leaveSelectedAtom(state, tr)) {
      _insertText(
        EditorState(doc: tr.doc, selection: tr.selection),
        tr,
        text,
        committed: committed,
        composition: composition,
      );
      return;
    }
    final schema = tr.doc.schema;
    final marks =
        tr.doc.resolve(state.selection.from).parent.type == 'codeBlock'
        ? const <Mark>[]
        : state.storedMarks ?? tr.doc.resolve(state.selection.from).marks;
    tr
        .replace(
          state.selection.from,
          state.selection.to,
          Slice(
            text.isEmpty
                ? Fragment.empty
                : Fragment([schema.node('text', text: text, marks: marks)]),
            0,
            0,
          ),
        )
        .setSelection(
          TextSelection(
            state.selection.from +
                text.length +
                (state.doc.resolve(state.selection.from).depth == 0 ? 1 : 0),
          ),
        );
    if (state.storedMarks != null) tr.setStoredMarks(marks);
    if (composition != null) tr.setMeta('composition', composition);
    if (committed) {
      final insertedFrom = tr.selection.head - text.length;
      final insertedTo = tr.selection.head;
      final mapFrom = tr.mapping.maps.length;
      _inputRules(tr);
      if (tr.metadata['inputRule'] != true) {
        final mapping = Mapping(tr.mapping.maps.skip(mapFrom));
        final from = mapping.map(insertedFrom, 1);
        final to = mapping.map(insertedTo, -1);
        if (from < to) _autolink(tr, insertedRange: (from: from, to: to));
      }
    }
  }

  bool _wrapCode(EditorState state, Transaction tr) {
    final from = state.selection.from, to = state.selection.to;
    final a = tr.doc.resolve(from), b = tr.doc.resolve(to);
    if (!a.parent.isTextblock ||
        a.parent.type == 'codeBlock' ||
        a.start() != b.start() ||
        state.toolbar.activeMarks.contains('code')) {
      return false;
    }
    final selected = a.parent.content.cut(from - a.start(), to - a.start());
    final schema = tr.doc.schema;
    if (selected.isEmpty ||
        selected.any(
          (n) => !n.isText || n.marks.any((m) => _excludes(schema, m, 'code')),
        )) {
      return false;
    }
    final saveRule = _captureRule(tr, a.blockIndex);
    tr
        .step(AddMarkStep(from, to, schema.mark('code')))
        .setSelection(TextSelection(to))
        .setStoredMarks(const [])
        .setMeta('closeHistory', true);
    saveRule();
    return true;
  }

  bool _markdownLink(
    Transaction tr,
    ResolvedPos cursor,
    String text,
    int windowStart,
  ) {
    final match = _linkInputRule.firstMatch(text);
    if (match == null) return false;
    final label = match[1]!, offset = windowStart + match.start;
    final content = cursor.parent.content;
    if (label.trim().isEmpty ||
        offset > 0 && content.cut(offset - 1, offset).inlineText() == '!') {
      return false;
    }
    final href = _markdownHref(match[2]!);
    if (href == null) return false;
    final nodes = content.cut(offset, cursor.parentOffset);
    final labelNodes = content.cut(offset, offset + 1 + label.length);
    final schema = tr.doc.schema;
    if (nodes.isEmpty ||
        nodes.any(
          (n) => !n.isText || n.marks.any((m) => _excludes(schema, m, 'link')),
        ) ||
        labelNodes.any((n) => n.marks.any((m) => m.type == 'link'))) {
      return false;
    }
    final start = cursor.start() + offset;
    final marks = tr.doc.resolve(start + 1).nodeAfter?.marks ?? const <Mark>[];
    tr
        .replace(start + 1 + label.length, tr.selection.head)
        .replace(start, start + 1)
        .step(
          AddMarkStep(
            start,
            start + label.length,
            schema.mark('link', {'href': href}),
          ),
        )
        .setSelection(TextSelection(start + label.length))
        .setStoredMarks(marks.where((m) => m.type != 'link').toList());
    return true;
  }

  // Text the composition inserted that still exists, in document order.
  List<({int from, int to})> _composedRanges(
    EditorState state,
    Object? composition,
  ) {
    final event = state.history._done.lastOrNull;
    if (composition == null || event?.composition != composition) return [];
    // A typing burst can join the same history event; only recent edits matter.
    final maps = event!.mapping.maps;
    var ranges = <({int from, int to})>[];
    for (final map in maps.skip(math.max(0, maps.length - 256))) {
      ranges = [
        for (final range in ranges)
          if (map.map(range.from, 1) case final from
              when from < map.map(range.to, -1))
            (from: from, to: map.map(range.to, -1)),
      ];
      if (map._ranges == null && map.newSize > 0) {
        ranges.add((from: map.from, to: map.from + map.newSize));
      }
    }
    final size = state.doc.content.size;
    return [
      for (final range in ranges)
        if (range.to <= size) range,
    ];
  }

  void _inputRules(Transaction tr) {
    final cursor = tr.doc.resolve(tr.selection.head);
    final block = cursor.parent;
    if (!block.isTextblock ||
        block.type == 'codeBlock' ||
        cursor.marks.any((m) => m.type == 'code')) {
      return;
    }
    final windowStart = math.max(0, cursor.parentOffset - 500);
    final text = block.content
        .cut(windowStart, cursor.parentOffset)
        .inlineText();
    final saveRule = _captureRule(tr, cursor.blockIndex);
    if (_structuralRule(tr, cursor, text, windowStart) ||
        _headingMatch(tr, cursor, text, windowStart) ||
        _markdownLink(tr, cursor, text, windowStart) ||
        _inlineMark(tr, cursor, text, windowStart)) {
      saveRule();
    }
  }

  bool _headingMatch(
    Transaction tr,
    ResolvedPos cursor,
    String text,
    int windowStart,
  ) {
    if (windowStart != 0) return false;
    final match = _headingRule.firstMatch(text);
    if (match == null) return false;
    final parent = cursor.node(cursor.depth - 1);
    final index = cursor.index(cursor.depth - 1);
    if (!parent.canReplace(
      index,
      index + 1,
      Fragment([tr.doc.schema.node('heading')]),
    )) {
      return false;
    }
    final start = cursor.start();
    tr.step(ReplaceStep(start, tr.selection.head, Slice.empty));
    final current = tr.doc.resolve(start).parent;
    tr.step(
      _SetNodeStep(
        start - 1,
        tr.doc.schema.node(
          'heading',
          attrs: {'level': match[1]!.length},
          content: current.content,
        ),
      ),
    );
    tr.setSelection(TextSelection(start));
    return true;
  }

  bool _inlineMark(
    Transaction tr,
    ResolvedPos cursor,
    String text,
    int windowStart,
  ) {
    final block = cursor.parent;
    for (final (delimiter, names, relaxed, pattern) in _inlineMarkRules) {
      final ch = delimiter[0];
      final match = pattern.firstMatch(text);
      if (match == null) continue;
      final inner = match[1]!;
      final before = match.start == 0 ? '' : text[match.start - 1];
      final boundary = before.isEmpty || _ruleWhitespace.hasMatch(before);
      final allowed = names.contains('code')
          ? before != '`'
          : (relaxed &&
                    inner.trim() == inner &&
                    (before.isEmpty ||
                        (before != ch && !_ruleWord.hasMatch(before)))) ||
                (boundary && inner.trim().isNotEmpty);
      if (!allowed) continue;
      final start = cursor.start() + windowStart + match.start;
      final end = tr.selection.head;
      // Delimiters must be editable under the same rule as their contents.
      final nodes = block.content.cut(
        start - cursor.start(),
        end - cursor.start(),
      );
      if (nodes.any(
        (n) =>
            !n.isText ||
            n.marks.any(
              (m) =>
                  m.type == 'code' ||
                  names.any((name) => _excludes(tr.doc.schema, m, name)),
            ),
      )) {
        continue;
      }
      final originalMarks =
          tr.doc.resolve(start).nodeAfter?.marks ?? const <Mark>[];
      tr.step(ReplaceStep(end - delimiter.length, end, Slice.empty));
      tr.step(ReplaceStep(start, start + delimiter.length, Slice.empty));
      for (final name in names) {
        tr.step(
          AddMarkStep(start, start + inner.length, tr.doc.schema.mark(name)),
        );
      }
      tr.setSelection(TextSelection(start + inner.length));
      tr.setStoredMarks(
        originalMarks.where((m) => !names.contains(m.type)).toList(),
      );
      return true;
    }
    return false;
  }

  void _undoInputRule(EditorState state, Transaction tr) {
    final rule = state._inputRule;
    if (rule == null) return;
    tr
        .step(
          _DocumentStep(
            rule.typed,
            BlockRange(rule.blocks.from, rule.blocks.newTo, rule.blocks.oldTo),
          ),
        )
        .setSelection(rule.selection)
        .setStoredMarks(rule.storedMarks)
        .setMeta('inputRule', true)
        .setMeta('closeHistory', true);
    tr.mapping = rule.mapping.invert();
  }
}

extension _StructuralInputRules on EditorCommands {
  // Enter never reaches the text input rules, so a fence typed alone on its
  // line becomes a code block here, like the typed-space form.
  bool _codeFenceEnter(Transaction tr) {
    final selection = tr.selection;
    if (selection is! TextSelection || !selection.empty) return false;
    final cursor = tr.doc.resolve(selection.head);
    final block = cursor.parent;
    if (block.type != 'paragraph' ||
        cursor.parentOffset != block.content.size) {
      return false;
    }
    final text = block.textContent;
    if (!_codeFenceRule.hasMatch(text)) return false;
    return _structuralRule(tr, cursor, '$text\n', 0);
  }

  bool _bulletToTask(
    Transaction tr,
    ResolvedPos cursor,
    Map<String, Object?> attrs,
  ) {
    final depth = cursor.depth;
    if (cursor.parent.type != 'paragraph' ||
        depth < 3 ||
        cursor.node(depth - 1).type != 'listItem' ||
        cursor.index(depth - 1) != 0 ||
        cursor.node(depth - 2).type != 'bulletList') {
      return false;
    }
    final parent = cursor.node(depth - 3), index = cursor.index(depth - 3);
    final schema = tr.doc.schema;
    if (!parent.canReplace(
      index,
      index + 1,
      Fragment([schema.node('taskList')]),
    )) {
      return false;
    }
    final start = cursor.start();
    tr.replace(start, tr.selection.head).setSelection(TextSelection(start));
    final pos = tr.doc.resolve(start);
    final itemDepth = pos.depth - 1, listDepth = pos.depth - 2;
    final list = pos.node(listDepth), itemIndex = pos.index(listDepth);
    final itemStart = pos.before(itemDepth), item = pos.node(itemDepth);
    final first = itemIndex == 0, last = itemIndex + 1 == list.childCount;
    // Keep the entire item content as the gap, including nested lists.
    final shell = Fragment([list.copy(Fragment.empty)]);
    final before = first ? Fragment.empty : shell;
    final after = last ? Fragment.empty : shell;
    final task = Fragment([
      schema.node('taskList', content: [schema.node('taskItem', attrs: attrs)]),
    ]);
    tr.step(
      ReplaceAroundStep(
        itemStart - (first ? 1 : 0),
        itemStart + item.nodeSize + (last ? 1 : 0),
        itemStart + 1,
        itemStart + item.nodeSize - 1,
        Slice(before.append(task).append(after), first ? 0 : 1, last ? 0 : 1),
        (first ? 0 : 1) + 2,
      ),
    );
    _joinLists(tr, 'taskList');
    return true;
  }

  bool _structuralRule(
    Transaction tr,
    ResolvedPos cursor,
    String text,
    int windowStart,
  ) {
    if (windowStart != 0) return false;
    String? type;
    Map<String, Object?>? attrs;
    final ordered = _orderedListRule.firstMatch(text);
    final task =
        _taskListRule.firstMatch(text) ??
        _prefixedTaskListRule.firstMatch(text);
    final code =
        _backtickCodeRule.firstMatch(text) ??
        _tildeCodeRule.firstMatch(text) ??
        _middleDotCodeRule.firstMatch(text);
    final hr =
        _horizontalRulePattern.hasMatch(text) ||
        _wideHorizontalRule.hasMatch(text);
    if (_bulletListRule.hasMatch(text) || _wideBulletListRule.hasMatch(text)) {
      type = 'bulletList';
    } else if (ordered != null) {
      type = 'orderedList';
      final digits = ordered[1]!.runes.map(
        (r) => r >= 0xff10 && r <= 0xff19 ? r - 0xfee0 : r,
      );
      attrs = {'start': int.parse(String.fromCharCodes(digits))};
    } else if (task != null || _wideTaskListRule.hasMatch(text)) {
      type = 'taskItem';
      attrs = {'checked': task?[2]?.toLowerCase() == 'x'};
    } else if (_blockquoteRule.hasMatch(text) ||
        _wideBlockquoteRule.hasMatch(text)) {
      type = 'blockquote';
    } else if (code != null) {
      type = 'codeBlock';
      attrs = {'language': code[1]};
    } else if (!hr) {
      return false;
    }
    final start = cursor.start();
    if (hr) {
      tr.replace(start, tr.selection.head);
      tr.setSelection(TextSelection(start));
      // The rule replaces the empty paragraph with the atom and adds no
      // trailing paragraph.
      tr.replace(
        start - 1,
        start - 1,
        Slice(Fragment([tr.doc.schema.node('horizontalRule')]), 0, 0),
      );
      tr.setSelection(Selection.near(tr.doc, tr.mapping.maps.last.map(start)));
      return true;
    }
    // textblock rules cannot replace the required first paragraph of an item.
    if (type == 'codeBlock') {
      final parent = cursor.node(cursor.depth - 1),
          i = cursor.index(cursor.depth - 1);
      if (!parent.canReplace(i, i + 1, Fragment([tr.doc.schema.node(type!)]))) {
        return false;
      }
    } else {
      final range = _blockRange(tr.doc, tr.selection);
      if (range == null) return false;
      if (_findWrapping(range, type!, attrs) == null) {
        return type == 'taskItem' && _bulletToTask(tr, cursor, attrs!);
      }
    }
    tr.replace(start, tr.selection.head);
    tr.setSelection(TextSelection(start));
    if (type == 'codeBlock') {
      _setBlock(
        EditorState(doc: tr.doc, selection: tr.selection),
        tr,
        type,
        attrs!,
      );
    } else {
      _wrap(tr, type, attrs);
      if (type == 'taskItem') {
        _joinLists(tr, 'taskList');
        return true;
      }
      final boundary = start - 1;
      final before = tr.doc.resolve(boundary).nodeBefore;
      if (before?.type == type &&
          _canJoin(tr.doc, boundary) &&
          (type != 'orderedList' ||
              before!.childCount + (before.attrs['start'] as int) ==
                  attrs!['start'])) {
        _joinAt(tr, boundary);
      }
    }
    return true;
  }
}

extension _InputRulesDispatch on EditorCommands {
  void _commitComposition(
    EditorState state,
    Transaction tr,
    Map<String, dynamic> args,
  ) {
    tr.setMeta('composition', args['composition']);
    final mapFrom = tr.mapping.maps.length;
    // Marked text the editor ends is still the IME's display form; like
    // UIKit text fields, keep its letters without iOS Pinyin's U+2006
    // separators.
    if (args['marked'] case (from: final int from, to: final int to)) {
      final separators = <int>[];
      tr.doc.nodesBetween(from, to, (node, position, _, _) {
        if (!node.isText) return true;
        final text = node.text!;
        final end = math.min(text.length, to - position);
        for (var i = math.max(0, from - position); i < end; i++) {
          if (text.codeUnitAt(i) == 0x2006) separators.add(position + i);
        }
        return false;
      });
      for (final position in separators.reversed) {
        tr.replace(position, position + 1);
      }
    }
    _inputRules(tr);
    if (tr.metadata['inputRule'] == true) return;
    final mapping = Mapping(tr.mapping.maps.skip(mapFrom));
    final ranges =
        [
            for (final range in _composedRanges(state, args['composition']))
              (from: mapping.map(range.from, 1), to: mapping.map(range.to, -1)),
          ].where((range) => range.from < range.to).toList()
          ..sort((a, b) => b.to.compareTo(a.to));
    for (final range in ranges) {
      _unlinkTrailingWhitespace(tr, range);
    }
    _autolink(tr);
  }
}
