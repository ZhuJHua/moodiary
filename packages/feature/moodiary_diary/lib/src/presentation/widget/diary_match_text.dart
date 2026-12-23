import 'package:flutter/foundation.dart' show internal;
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

@internal
class DiaryMatchText extends StatelessWidget {
  const DiaryMatchText(
    this.text, {
    super.key,
    required this.query,
    required this.style,
    this.maxLines = 1,
  });
  final String text, query;
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    if (query.isEmpty && !text.contains(searchHitStart)) {
      return Text(text, style: style, maxLines: maxLines, overflow: .ellipsis);
    }
    final match = style.copyWith(
      backgroundColor: context.theme.colors.accentSoft,
      color: context.theme.colors.onAccentSoft,
    );
    final spans = <TextSpan>[];
    if (text.contains(searchHitStart)) {
      for (final (part, hit) in splitSearchHighlight(text)) {
        spans.add(TextSpan(text: part, style: hit ? match : null));
      }
    } else {
      var start = 0;
      for (final hit in RegExp(
        RegExp.escape(query),
        caseSensitive: false,
      ).allMatches(text)) {
        spans.add(TextSpan(text: text.substring(start, hit.start)));
        spans.add(TextSpan(text: hit[0], style: match));
        start = hit.end;
      }
      spans.add(TextSpan(text: text.substring(start)));
    }
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      maxLines: maxLines,
      overflow: .ellipsis,
    );
  }
}
