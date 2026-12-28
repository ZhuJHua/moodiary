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

/// A reference under the pointer, in the editor's coordinates.
typedef TiptapReferenceHover = ({String id, Rect rect});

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
    this.triggerRect,
    this.items = const [],
    this.itemsQuery,
    this.selectedIndex = 0,
    this.loading = true,
  });
  final m.ReferenceMatch match;
  final Rect caretRect;

  /// Where the trigger starts; null until the first layout after it was typed.
  final Rect? triggerRect;

  /// The latest results, kept while a newer query is loading.
  final List<TiptapReferenceItem> items;

  /// The query that produced [items]; null before the first results.
  final String? itemsQuery;
  final int selectedIndex;
  final bool loading;
  String get query => match.query;
  int get from => match.from;
  int get to => match.to;

  TiptapReferenceSuggestion _copyWith({
    m.ReferenceMatch? match,
    Rect? caretRect,
    Rect? triggerRect,
    int? selectedIndex,
    bool? loading,
  }) => TiptapReferenceSuggestion(
    match: match ?? this.match,
    caretRect: caretRect ?? this.caretRect,
    triggerRect: triggerRect ?? this.triggerRect,
    items: items,
    itemsQuery: itemsQuery,
    selectedIndex: selectedIndex ?? this.selectedIndex,
    loading: loading ?? this.loading,
  );
}

String? _clipboardText, _clipboardHtml;
m.Slice? _clipboardSlice;
