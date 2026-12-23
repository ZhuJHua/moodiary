library;

typedef ChunkSpan = ({int start, int len});

// A conservative proxy for the 512-token limit.
List<ChunkSpan> chunkOffsets(String text, {int maxChars = 400}) {
  final spans = <ChunkSpan>[];
  var runStart = -1;
  var runEnd = -1;

  void flush() {
    if (runStart < 0) return;
    var s = runStart;
    var remaining = runEnd - runStart;
    while (remaining > maxChars) {
      spans.add((start: s, len: maxChars));
      s += maxChars;
      remaining -= maxChars;
    }
    if (remaining > 0) spans.add((start: s, len: remaining));
    runStart = -1;
    runEnd = -1;
  }

  var offset = 0;
  for (final line in text.split('\n')) {
    final lineStart = offset;
    offset +=
        line.length +
        1; // +1 for the \n removed by split; harmless on the last line.
    if (line.trim().isEmpty) {
      continue;
    }
    if (runStart < 0) {
      runStart = lineStart;
      runEnd = lineStart + line.length;
    } else if ((lineStart + line.length) - runStart <= maxChars) {
      runEnd = lineStart + line.length;
    } else {
      flush();
      runStart = lineStart;
      runEnd = lineStart + line.length;
    }
  }
  flush();
  return spans;
}
