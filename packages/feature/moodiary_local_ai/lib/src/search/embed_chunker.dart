library;

import 'dart:math';

typedef ChunkSpan = ({int start, int len});

const _maxChars = 800;
const _overlapChars = 100;
const _overlapWindow = 40;
const _minBlockChars = 200;
const _minSentenceChars = 400;
const _minClauseChars = 600;

bool splitsUtf16Surrogate(String text, int index) =>
    index > 0 &&
    index < text.length &&
    (text.codeUnitAt(index - 1) & 0xFC00) == 0xD800 &&
    (text.codeUnitAt(index) & 0xFC00) == 0xDC00;

List<ChunkSpan> chunkOffsets(String text) {
  var endLimit = text.length;
  while (endLimit > 0 && _isSpace(text.codeUnitAt(endLimit - 1))) {
    endLimit--;
  }
  var pos = 0;
  while (pos < endLimit && _isSpace(text.codeUnitAt(pos))) {
    pos++;
  }
  if (pos >= endLimit) return const [];

  final spans = <ChunkSpan>[];
  var prevCut = 0;
  while (pos < endLimit) {
    while (pos < endLimit && _isSpace(text.codeUnitAt(pos))) {
      pos++;
    }
    if (pos >= endLimit) break;
    if (endLimit - pos <= _maxChars) {
      spans.add((start: pos, len: endLimit - pos));
      break;
    }
    var maxEnd = pos + _maxChars;
    if (splitsUtf16Surrogate(text, maxEnd)) maxEnd--;
    final cut = _pickEnd(text, pos, maxEnd, prevCut);
    var spanEnd = cut;
    while (spanEnd > pos && _isSpace(text.codeUnitAt(spanEnd - 1))) {
      spanEnd--;
    }
    spans.add((start: pos, len: spanEnd - pos));
    var afterCut = cut;
    while (afterCut < endLimit && _isSpace(text.codeUnitAt(afterCut))) {
      afterCut++;
    }
    prevCut = afterCut;
    pos = _pickOverlapStart(text, pos, spanEnd, afterCut);
  }
  return spans;
}

int? _lastBreak(int lo, int hi, bool Function(int i) match) {
  for (var i = hi; i >= lo; i--) {
    if (match(i)) return i;
  }
  return null;
}

int _pickEnd(String text, int start, int maxEnd, int prevCut) {
  int floor(int offset) => max(start + offset, prevCut + 1);
  final minBlock = floor(_minBlockChars);
  return _lastBreak(minBlock, maxEnd, (i) {
        if (text.codeUnitAt(i - 1) != 0x0A) return false;
        var j = i - 1;
        while (j > minBlock && _isHorizontalSpace(text.codeUnitAt(j - 1))) {
          j--;
        }
        return j >= minBlock && text.codeUnitAt(j - 1) == 0x0A;
      }) ??
      _lastBreak(minBlock, maxEnd, (i) => text.codeUnitAt(i - 1) == 0x0A) ??
      _lastBreak(
        floor(_minSentenceChars),
        maxEnd,
        (i) => _isSentenceEnd(text, i),
      ) ??
      _lastBreak(floor(_minClauseChars), maxEnd, (i) {
        final c = text.codeUnitAt(i - 1);
        return _isSpace(c) || c == 0xFF0C || c == 0x3001 || c == 0x2C;
      }) ??
      maxEnd;
}

int _pickOverlapStart(String text, int prevStart, int spanEnd, int afterCut) {
  final target = spanEnd - _overlapChars;
  final lo = max(
    prevStart + 1,
    max(target - _overlapWindow, afterCut - _overlapChars - _overlapWindow),
  );
  if (lo >= spanEnd) return afterCut;
  final hi = min(spanEnd, target + _overlapWindow);
  final cut =
      _lastBreak(lo, hi, (i) => text.codeUnitAt(i - 1) == 0x0A) ??
      _lastBreak(lo, hi, (i) => _isSentenceEnd(text, i)) ??
      _lastBreak(lo, hi, (i) => _isSpace(text.codeUnitAt(i - 1)));
  if (cut != null) return cut;
  var next = target.clamp(lo, spanEnd);
  if (splitsUtf16Surrogate(text, next)) {
    next = next - 1 > prevStart ? next - 1 : next + 1;
  }
  return next;
}

bool _isSentenceEnd(String text, int index) {
  var i = index - 1;
  if (_isClosingQuote(text.codeUnitAt(i))) {
    if (i == 0) return false;
    i--;
  }
  final c = text.codeUnitAt(i);
  if (c == 0x3002 || c == 0xFF01 || c == 0xFF1F || c == 0xFF1B || c == 0xFF0E) {
    return true;
  }
  return (c == 0x2E || c == 0x21 || c == 0x3F || c == 0x3B) &&
      index < text.length &&
      _isSpace(text.codeUnitAt(index));
}

bool _isClosingQuote(int c) =>
    c == 0x201D ||
    c == 0x2019 ||
    c == 0x300D ||
    c == 0x300F ||
    c == 0xFF09 ||
    c == 0x29 ||
    c == 0x22;

bool _isHorizontalSpace(int c) => c == 0x20 || c == 0x09 || c == 0x0D;

bool _isSpace(int c) =>
    c <= 0x20 ||
    c == 0x3000 ||
    c == 0x00A0 ||
    (c >= 0x2000 && c <= 0x200A) ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x202F ||
    c == 0x205F ||
    c == 0xFEFF ||
    c == 0x0085 ||
    c == 0x1680;
