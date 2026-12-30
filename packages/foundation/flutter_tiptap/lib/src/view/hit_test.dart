part of '../editor.dart';

bool _hasCode(List<m.Mark>? marks) =>
    marks?.any((mark) => mark.type == 'code') == true;

List<m.Mark> _inclusive(m.Node doc, List<m.Mark>? marks) => [
  if (marks != null)
    for (final mark in marks)
      if (doc.schema.marks[mark.type]?.inclusive != false) mark,
];

({List<m.Mark> inside, List<m.Mark> outside})? _codeSides(m.ResolvedPos pos) {
  if (!pos.parent.isTextblock ||
      pos.parent.type == 'codeBlock' ||
      pos.textOffset != 0) {
    return null;
  }
  final before = pos.nodeBefore?.marks, after = pos.nodeAfter?.marks;
  if (_hasCode(before) == _hasCode(after)) return null;
  final leading = _hasCode(after);
  return (
    inside: _inclusive(pos.doc, leading ? after : before),
    outside: _inclusive(pos.doc, leading ? before : after),
  );
}

extension _ViewportHitTest on _RenderEditorViewport {
  int? _taskAt(Offset point) {
    if (_heights == null || _doc.rowCount == 0) return null;
    final index = _rowIndexAt(point);
    for (final block in _contentBlocks(index)) {
      if (block.clip != null && !block.clip!.contains(point)) continue;
      final rect = _checkboxFor(block.row, block.origin);
      if (rect?.inflate(3).contains(point) == true) return block.taskPosition;
    }
    return null;
  }

  m.Node? _referenceAt(Offset point) => _referenceHit(point)?.$1;

  (m.Node, Rect)? _referenceHit(Offset point) {
    if (_heights == null || _doc.rowCount == 0) return null;
    for (final block in _contentBlocks(_rowIndexAt(point))) {
      if (block.clip != null && !block.clip!.contains(point)) continue;
      final found = _referenceIn(block.layout, block.textOrigin, point);
      if (found != null) return found;
    }
    return null;
  }

  (m.Node, Rect)? _referenceIn(
    _BlockLayout layout,
    Offset origin,
    Offset point,
  ) {
    var y = origin.dy;
    for (final chunk in layout.chunks) {
      final boxes = chunk.paragraph!.getBoxesForPlaceholders();
      for (var c = 0; c < chunk.chips.length; c++) {
        final rect = boxes[chunk.chips[c].$3].toRect().shift(
          Offset(origin.dx, y),
        );
        if (rect.contains(point)) return (chunk.chips[c].$1, rect);
      }
      y += chunk.height;
    }
    return null;
  }

  bool _trailingGapAt(Offset point) {
    if (_readOnly || _doc.rowCount == 0 || point.dy < _contentBottom) {
      return false;
    }
    final last = _doc.content.last;
    return m.isMediaNode(last) ||
        last.type == 'table' ||
        last.type == 'codeBlock';
  }

  bool _inChrome(Offset point) {
    final y = point.dy + _paintOffset;
    if (y >= _style.padding.top && y < _style.padding.top + _headerHeight) {
      return true;
    }
    if (_footerHeight == 0 || _heights == null) return false;
    final footerTop = _contentTop + _heights!.totalHeight;
    return y >= footerTop &&
        y < footerTop + _footerHeight &&
        (!_trailingGapAt(point) ||
            hitTestChildren(BoxHitTestResult(), position: point));
  }

  Rect _caretForInput(int position) {
    if (_heights == null || _doc.rowCount == 0) return caretRect(position);
    final i = _indexForPosition(position);
    final cached = _layouts[_row(i).node];
    if (i >= _firstVisible && i < _lastVisible ||
        cached?.width == _contentWidth && identical(cached?.style, _style)) {
      final selection = _controller.state.selection;
      return selection.empty && position == selection.head
          ? _targetCaretRect(selection)
          : caretRect(position);
    }
    final text = _style.forBlock(_row(i).node);
    return _origin(i) &
        Size(_style.caretWidth, (text.fontSize ?? 17) * (text.height ?? 1.5));
  }

  Rect _visualCaretRect(int position) {
    _lastCaretGeometry = _controller.state.selection is m.GapSelection
        ? null
        : _textCaretGeometry(position);
    return _lastCaretGeometry?.rect ?? caretRect(position);
  }

  Rect _targetCaretRect(m.Selection selection) => selection is m.GapSelection
      ? _gapCaretRect(selection.head)
      : _textCaretGeometry(selection.head)?.rect ?? caretRect(selection.head);

  List<m.Mark>? _activeMarksAt(int position) {
    final state = _controller.state;
    return state.selection is m.TextSelection &&
            state.selection.empty &&
            position == state.selection.head
        ? state.storedMarks ?? state.doc.resolve(position).marks
        : null;
  }

  _CaretGeometry? _textCaretGeometry(int position, {List<m.Mark>? marks}) {
    if (_doc.rowCount == 0 || _heights == null) return null;
    final i = _indexForPosition(position), row = _row(i);
    if (row.value.isAtomRow) return null;
    final layout = _layoutBlock(i), origin = _origin(i);
    return layout
        .caretGeometry(
          (position - row.position - 1).clamp(0, layout.node.content.size),
          _style.caretWidth,
          _style.caretHeightFactor,
          activeMarks: marks ?? _activeMarksAt(position),
        )
        .shift(origin);
  }

  TextRange _boundary(int position, bool word) {
    if (_doc.rowCount == 0) return const TextRange.collapsed(0);
    final i = _indexForPosition(position), start = _row(i).position;
    final layout = _layoutBlock(i);
    if (!layout.hasText && layout is! _TableRowLayout) {
      return TextRange(start: start, end: start + layout.node.nodeSize);
    }
    final range = layout.boundary(
      (position - start - 1).clamp(0, layout.node.content.size),
      word: word,
      activeMarks: word ? null : _activeMarksAt(position),
    );
    return TextRange(
      start: start + 1 + math.max(0, range.start),
      end: start + 1 + math.max(0, range.end),
    );
  }

  Rect? _childTableClip(_NodeViewParentData data) {
    if (data.row < 0 || _doc.rowCount == 0) return null;
    final index = _indexForPosition(data.position), row = _row(index);
    if (row.table == null) return null;
    final cell = cellRect(data.position);
    if (cell == null) return null;
    Rect? clip;
    for (final block in _contentBlocks(index)) {
      if (block.containsPosition(data.position)) {
        clip = block.clip;
        break;
      }
    }
    final visible = clip == null
        ? cell
        : cell.intersect(Rect.fromLTWH(clip.left, 0, clip.width, size.height));
    return visible.intersect(
      Rect.fromLTWH(
        _rowOrigin(index).dx,
        0,
        _contentWidth - row.indent,
        size.height,
      ),
    );
  }
}
