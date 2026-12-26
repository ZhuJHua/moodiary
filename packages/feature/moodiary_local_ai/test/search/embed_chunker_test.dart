import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_local_ai/src/search/embed_chunker.dart';

String sliceOf(String text, ChunkSpan s) =>
    text.substring(s.start, s.start + s.len);

bool hasLoneSurrogate(String s) {
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if ((c & 0xFC00) == 0xD800) {
      if (i + 1 >= s.length || (s.codeUnitAt(i + 1) & 0xFC00) != 0xDC00) {
        return true;
      }
      i++;
    } else if ((c & 0xFC00) == 0xDC00) {
      return true;
    }
  }
  return false;
}

void main() {
  test('空文本与纯空白无分块', () {
    expect(chunkOffsets(''), isEmpty);
    expect(chunkOffsets('\n\n  \n'), isEmpty);
  });

  test('短段落合并进同一块，偏移切回原文', () {
    const text = '第一段。\n\n第二段。';
    final spans = chunkOffsets(text);
    expect(spans, hasLength(1));
    expect(sliceOf(text, spans.single), text);
  });

  test('超过 ~800 上限时优先按段落切分并保留 ~100 字符重叠', () {
    final a = '甲' * 500;
    final b = '乙' * 500;
    final text = '$a\n\n$b';
    final spans = chunkOffsets(text);
    expect(spans, hasLength(2));
    expect(sliceOf(text, spans[0]), a);
    final second = sliceOf(text, spans[1]);
    expect(second, startsWith('甲' * 100));
    expect(second, endsWith(b));
  });

  test('无空行时依次偏好换行与句末标点边界', () {
    final line1 = '第一行${'内容' * 250}';
    final line2 = '第二行${'结尾' * 250}';
    final byLine = '$line1\n$line2';
    final lineSpans = chunkOffsets(byLine);
    expect(lineSpans, hasLength(2));
    expect(sliceOf(byLine, lineSpans[0]), line1);

    final s1 = '${'叙事' * 280}。';
    final s2 = '${'后续' * 280}。';
    final bySentence = '$s1$s2';
    final sentenceSpans = chunkOffsets(bySentence);
    expect(sentenceSpans, hasLength(2));
    expect(sliceOf(bySentence, sentenceSpans[0]), s1);
    expect(sliceOf(bySentence, sentenceSpans[1]), endsWith(s2));
  });

  test('超长连续单段按 800 切块并保留 100 重叠', () {
    final text = 'x' * 2000;
    final spans = chunkOffsets(text);
    expect(spans, [
      (start: 0, len: 800),
      (start: 700, len: 800),
      (start: 1400, len: 600),
    ]);
  });

  test('Emoji 与扩展区汉字位于块尾或重叠起点时绝不切碎 UTF-16 代理对', () {
    for (final astral in ['😀', '𠮷']) {
      expect(astral.length, 2);
      final atEnd = '${'a' * 799}$astral${'b' * 799}';
      final endSpans = chunkOffsets(atEnd);
      for (final span in endSpans) {
        expect(splitsUtf16Surrogate(atEnd, span.start), isFalse);
        expect(splitsUtf16Surrogate(atEnd, span.start + span.len), isFalse);
        expect(hasLoneSurrogate(sliceOf(atEnd, span)), isFalse);
      }
      expect(endSpans.any((s) => sliceOf(atEnd, s).contains(astral)), isTrue);

      final atOverlap = '${'a' * 699}$astral${'b' * 900}';
      final overlapSpans = chunkOffsets(atOverlap);
      for (final span in overlapSpans) {
        expect(splitsUtf16Surrogate(atOverlap, span.start), isFalse);
        expect(splitsUtf16Surrogate(atOverlap, span.start + span.len), isFalse);
        expect(hasLoneSurrogate(sliceOf(atOverlap, span)), isFalse);
      }
      expect(sliceOf(atOverlap, overlapSpans[0]), contains(astral));
      expect(sliceOf(atOverlap, overlapSpans[1]), contains(astral));
    }
  });
}
