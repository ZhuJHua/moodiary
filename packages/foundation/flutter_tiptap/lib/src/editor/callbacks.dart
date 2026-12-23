part of '../editor.dart';

typedef TiptapNodeViewBuilder = Widget Function(
  BuildContext context,
  TiptapNodeView node,
);

/// Estimates a custom node's height before its widget is laid out.
typedef TiptapNodeHeightEstimator = double? Function(m.Node node, double width);

/// Converts pasted text to document JSON, or returns null to paste the text.
typedef TiptapPasteText = FutureOr<Map<String, dynamic>?> Function(String text);

/// Loads reference candidates with a cancellation signal for superseded requests.
typedef TiptapReferenceCandidates = Future<List<TiptapReferenceItem>> Function(
  String query,
  TiptapCancellation cancellation,
);

class TiptapNodeView {
  const TiptapNodeView({
    required this.node,
    required this.position,
    required this.selected,
    required this.width,
    required this.updateAttrs,
  });
  final m.Node node;
  final int position;
  final bool selected;
  final double width;
  final ValueChanged<Map<String, Object?>> updateAttrs;
}

class TiptapReferenceItem {
  const TiptapReferenceItem({required this.id, required this.label});
  final String id, label;
}

class TiptapCancellation {
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  void _cancel() {
    if (_cancelled) return;
    _cancelled = true;
  }
}

class TiptapReferenceSuggestion {
  const TiptapReferenceSuggestion({
    required this.match,
    required this.caretRect,
    this.items = const [],
    this.selectedIndex = 0,
    this.loading = true,
  });
  final m.ReferenceMatch match;
  final Rect caretRect;
  final List<TiptapReferenceItem> items;
  final int selectedIndex;
  final bool loading;
  String get query => match.query;
  int get from => match.from;
  int get to => match.to;
}

String? _clipboardText, _clipboardHtml;
m.Slice? _clipboardSlice;
