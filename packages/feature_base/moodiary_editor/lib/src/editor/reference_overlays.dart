part of 'editor_widget.dart';

const double _suggestionWidth = 320;
const double _suggestionMaxHeight = 280;
const double _dockedMaxHeight = 194;
const double _dockedMaxWidth = 520;
const double _dockedInset = 8;
const double _anchorGap = 6;

class _LinkItem extends ft.TiptapReferenceItem {
  _LinkItem(this.candidate) : super(id: candidate.id, label: candidate.label);
  final DiaryLinkCandidate candidate;
}

/// Places a panel under its anchor, or above it where there is more room.
class _AnchoredLayout extends SingleChildLayoutDelegate {
  const _AnchoredLayout(this.anchor);
  final Rect anchor;

  static const _margin = 8.0;

  double _below(double height) => height - anchor.bottom - _anchorGap - _margin;
  double get _above => anchor.top - _anchorGap - _margin;
  bool _opensDown(double height) {
    final below = _below(height);
    return below >= _suggestionMaxHeight || below >= _above;
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final height = constraints.maxHeight;
    final room = _opensDown(height) ? _below(height) : _above;
    return BoxConstraints(
      maxWidth: math.min(_suggestionWidth, constraints.maxWidth - _margin * 2),
      maxHeight: room.clamp(0.0, _suggestionMaxHeight),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    anchor.left.clamp(
      _margin,
      math.max(_margin, size.width - child.width - _margin),
    ),
    _opensDown(size.height)
        ? anchor.bottom + _anchorGap
        : anchor.top - _anchorGap - child.height,
  );

  @override
  bool shouldRelayout(_AnchoredLayout oldDelegate) =>
      anchor != oldDelegate.anchor;
}

class _LinkSuggestions extends StatelessWidget {
  const _LinkSuggestions({
    required this.host,
    required this.docked,
    this.panel,
  });
  final MoodiaryEditorHost host;
  final ImePanelController<EditorPanel>? panel;

  /// Above the mobile toolbar instead of at the caret.
  final bool docked;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      host.editor.suggestion,
      host.focusTarget,
      panel,
    ]),
    builder: (context, _) {
      final suggestion = host.editor.suggestion.value;
      if (suggestion == null ||
          host.readOnly ||
          host.focusTarget.value != .editor ||
          panel?.type == .custom) {
        return const SizedBox.shrink();
      }
      final list = _SuggestionPanel(
        suggestion: suggestion,
        docked: docked,
        onHighlight: host.editor.highlightReferenceSuggestion,
        onPick: (item) {
          if (docked) MHaptics.selection(context);
          host.editor.insertReference(item);
        },
      );
      if (docked) {
        return Positioned(
          left: _dockedInset,
          right: _dockedInset,
          bottom: _dockedInset,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _dockedMaxWidth),
              child: list,
            ),
          ),
        );
      }
      final trigger = suggestion.triggerRect, caret = suggestion.caretRect;
      final viewport = host.editorKey.currentState?.geometry?.viewportSize;
      if (trigger == null ||
          viewport == null ||
          caret.bottom <= 0 ||
          caret.top >= viewport.height) {
        return const SizedBox.shrink();
      }
      return Positioned.fill(
        child: CustomSingleChildLayout(
          delegate: _AnchoredLayout(
            Rect.fromLTRB(
              trigger.left,
              math.min(trigger.top, caret.top),
              trigger.left,
              caret.bottom,
            ),
          ),
          child: list,
        ),
      );
    },
  );
}

class _SuggestionPanel extends StatefulWidget {
  const _SuggestionPanel({
    required this.suggestion,
    required this.docked,
    required this.onHighlight,
    required this.onPick,
  });
  final ft.TiptapReferenceSuggestion suggestion;
  final bool docked;
  final ValueChanged<int> onHighlight;
  final ValueChanged<ft.TiptapReferenceItem> onPick;

  @override
  State<_SuggestionPanel> createState() => _SuggestionPanelState();
}

class _SuggestionPanelState extends State<_SuggestionPanel> {
  final _current = GlobalKey();
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(_SuggestionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.suggestion, next = widget.suggestion;
    if (!identical(previous.items, next.items)) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } else if (previous.selectedIndex != next.selectedIndex) {
      _reveal(up: next.selectedIndex < previous.selectedIndex);
    }
  }

  void _reveal({required bool up}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final row = _current.currentContext;
        if (row == null) return;
        unawaited(
          Scrollable.ensureVisible(
            row,
            alignmentPolicy: up ? .keepVisibleAtStart : .keepVisibleAtEnd,
          ),
        );
      });

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final l10n = context.l10n.editor.diaryLinks;
    final suggestion = widget.suggestion, docked = widget.docked;
    final query = suggestion.itemsQuery;
    final double inset = docked ? 6 : 4;
    final list = ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: docked ? _dockedMaxHeight : _suggestionMaxHeight,
      ),
      child: SingleChildScrollView(
        controller: _scroll,
        primary: false,
        padding: EdgeInsets.symmetric(
          horizontal: inset,
          vertical: inset - _SuggestionRow.gap,
        ),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            if (suggestion.items.isEmpty)
              Padding(
                padding: const .symmetric(horizontal: 14, vertical: 9),
                child: Text(
                  suggestion.loading
                      ? l10n.searching
                      : query == ''
                      ? l10n.noOthers
                      : l10n.noMatch,
                  style: theme.typography.bodyMedium.textMuted,
                ),
              )
            else if (query == '')
              Padding(
                padding: .fromLTRB(14, docked ? 8 : 6, 12, docked ? 4 : 3),
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.recent,
                    style: theme.typography.labelSmall.textMuted,
                  ),
                ),
              ),
            for (final (index, item) in suggestion.items.indexed)
              if (item is _LinkItem)
                MouseRegion(
                  onHover: (_) => widget.onHighlight(index),
                  child: _SuggestionRow(
                    key: index == suggestion.selectedIndex ? _current : null,
                    candidate: item.candidate,
                    query: query ?? '',
                    docked: docked,
                    inset: inset,
                    current: !docked && index == suggestion.selectedIndex,
                    onTap: () => widget.onPick(item),
                  ),
                ),
          ],
        ),
      ),
    );
    return docked
        ? FloatingCard(padding: .zero, child: list)
        : ExcludeFocus(child: MSurface.floating(radius: 12, child: list));
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    super.key,
    required this.candidate,
    required this.query,
    required this.docked,
    required this.inset,
    required this.current,
    required this.onTap,
  });
  final DiaryLinkCandidate candidate;
  final String query;
  final bool docked, current;
  final double inset;
  final VoidCallback onTap;

  static const double gap = 1.5;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme, colors = theme.colors;
    final fill = current ? colors.fillHover : MColors.transparent;
    return Padding(
      padding: const .symmetric(vertical: gap),
      child: Semantics(
        selected: current,
        child: MInkWell(
          backgroundColor: fill,
          hoverColor: fill,
          pressedColor: colors.fillPressed,
          borderRadius: MuiRadius.inside(MuiRadius.of(context)!, inset),
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: theme.density.menuItemMin),
            padding: .fromLTRB(14, docked ? 10 : 5, 12, docked ? 10 : 5),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .start,
                    spacing: 1,
                    children: [
                      components.DiaryMatchText(
                        candidate.label,
                        query: query,
                        style: docked
                            ? theme.typography.bodyLarge.text
                            : theme.typography.bodyMedium.text,
                      ),
                      if (candidate.excerpt case final excerpt?)
                        components.DiaryMatchText(
                          excerpt,
                          query: query,
                          style: theme.typography.bodySmall.textMuted,
                        ),
                    ],
                  ),
                ),
                if (candidate.date case final date?)
                  Text(
                    date,
                    style: theme.typography.bodySmall.textMuted.tabular,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Previews the diary behind a chip once the mouse rests on it.
class _LinkPreviewLayer extends StatefulWidget {
  const _LinkPreviewLayer({required this.hovered, required this.load});
  final ValueListenable<ft.TiptapReferenceHover?> hovered;
  final Future<DiaryLinkPreview?> Function(String id) load;

  @override
  State<_LinkPreviewLayer> createState() => _LinkPreviewLayerState();
}

class _LinkPreviewLayerState extends State<_LinkPreviewLayer> {
  Timer? _rest;
  ({Rect anchor, DiaryLinkPreview? preview})? _shown;

  @override
  void initState() {
    super.initState();
    widget.hovered.addListener(_hoverChanged);
  }

  void _hoverChanged() {
    _rest?.cancel();
    if (_shown != null && mounted) setState(() => _shown = null);
    final hover = widget.hovered.value;
    if (hover == null) return;
    _rest = Timer(const Duration(milliseconds: 400), () async {
      final preview = await widget.load(hover.id);
      if (!mounted || widget.hovered.value != hover) return;
      setState(() => _shown = (anchor: hover.rect, preview: preview));
    });
  }

  @override
  void dispose() {
    _rest?.cancel();
    widget.hovered.removeListener(_hoverChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox.shrink();
    final type = context.theme.typography;
    final preview = shown.preview;
    return IgnorePointer(
      child: CustomSingleChildLayout(
        delegate: _AnchoredLayout(shown.anchor),
        child: MSurface.floating(
          radius: 12,
          padding: const .symmetric(horizontal: 14, vertical: 12),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            spacing: 8,
            children: preview == null
                ? [
                    Text(
                      context.l10n.diary.linkNotFound,
                      style: type.bodyMedium.textMuted,
                    ),
                  ]
                : [
                    Text(
                      [preview.date, ?preview.category].join(' · '),
                      style: type.bodySmall.textMuted.tabular,
                    ),
                    if (preview.text.isNotEmpty)
                      Text(
                        preview.text,
                        maxLines: 4,
                        overflow: .ellipsis,
                        style: type.bodyMedium.text,
                      ),
                  ],
          ),
        ),
      ),
    );
  }
}
