import 'package:mui/mui.dart';

import '../basic/menu_panel.dart';

class MTextSelectionMenu extends StatelessWidget {
  const MTextSelectionMenu({
    super.key,
    required this.anchorAbove,
    this.anchorBelow,
    required this.items,
    required this.onDismiss,
    this.groupId = EditableText,
  });

  final Offset anchorAbove;
  final Offset? anchorBelow;
  final List<(IconData, String, VoidCallback?)> items;
  final VoidCallback onDismiss;
  final Object groupId;

  static Widget editable(EditableTextState state) {
    if (SystemContextMenu.isSupportedByField(state)) {
      return SystemContextMenu.editableText(editableTextState: state);
    }
    return MTextSelectionMenu.buttonItems(
      state.context,
      anchors: state.contextMenuAnchors,
      buttons: state.contextMenuButtonItems,
      groupId: state.widget.groupId,
      onDismiss: () => state.hideToolbar(false),
    );
  }

  static Widget selectable(SelectableRegionState state) => TapRegion(
    groupId: SelectableRegion,
    child: MTextSelectionMenu.buttonItems(
      state.context,
      anchors: state.contextMenuAnchors,
      buttons: state.contextMenuButtonItems,
      groupId: state,
      onDismiss: () => state.hideToolbar(false),
    ),
  );

  factory MTextSelectionMenu.buttonItems(
    BuildContext context, {
    required TextSelectionToolbarAnchors anchors,
    required List<ContextMenuButtonItem> buttons,
    required Object groupId,
    required VoidCallback onDismiss,
  }) {
    final labels = WidgetsLocalizations.of(context);
    (IconData, String, VoidCallback?)? resolve(ContextMenuButtonItem item) {
      final icon = switch (item.kind) {
        .cut => LucideIcons.scissors,
        .copy => LucideIcons.copy,
        .paste => LucideIcons.clipboardPaste,
        .selectAll => LucideIcons.textSelect,
        .delete => LucideIcons.trash2,
        .lookUp => LucideIcons.bookOpen,
        .searchWeb => LucideIcons.search,
        .share => LucideIcons.share,
        .liveTextInput => LucideIcons.scanText,
        .translate => LucideIcons.languages,
        _ => LucideIcons.ellipsis,
      };
      final label = switch (item.label) {
        final String text when text.trim().isNotEmpty => text,
        _ => switch (item.kind) {
          .cut => labels.cutButtonLabel,
          .copy => labels.copyButtonLabel,
          .paste => labels.pasteButtonLabel,
          .selectAll => labels.selectAllButtonLabel,
          .delete => context.muiL10n.remove,
          .lookUp => labels.lookUpButtonLabel,
          .searchWeb => labels.searchWebButtonLabel,
          .share => labels.shareButtonLabel,
          .liveTextInput => context.muiL10n.liveTextInput,
          .translate => context.muiL10n.translate,
          _ => null,
        },
      };
      return label == null ? null : (icon, label, item.onPressed);
    }

    return MTextSelectionMenu(
      anchorAbove: anchors.primaryAnchor,
      anchorBelow: anchors.secondaryAnchor,
      items: [for (final item in buttons) ?resolve(item)],
      groupId: groupId,
      onDismiss: onDismiss,
    );
  }

  // The field shares the group: its own gestures decide whether the menu stays.
  Widget _region(Widget child) => TapRegion(
    groupId: groupId,
    onTapOutside: (_) => onDismiss(),
    child: ExcludeFocus(child: child),
  );

  // Clears the range handles' knobs above and below the selection.
  static const _gap = 18.0, _height = 68.0, _inset = 6.0;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    if (context.theme.density.mode == MuiInputMode.pointer) {
      return CustomSingleChildLayout(
        delegate: DesktopTextSelectionToolbarLayoutDelegate(
          anchor: anchorAbove,
        ),
        child: _region(
          MenuPanel(
            children: [
              for (final (icon, label, action) in items)
                MenuPanelRow(
                  entry: MMenuEntry(
                    value: label,
                    label: label,
                    icon: icon,
                    enabled: action != null,
                  ),
                  onTap: action,
                ),
            ],
          ),
        ),
      );
    }
    final lower = anchorBelow ?? anchorAbove;
    final theme = context.theme;
    final colors = theme.colors,
        foreground = colors.onSurface,
        top = MediaQuery.paddingOf(context).top + 8,
        above = anchorAbove - Offset(8, top + _gap),
        below = lower - Offset(8, top - _gap),
        fitsAbove = above.dy >= _height;
    final style = theme.typography.labelSmall.withColor(foreground);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(
          scale: .7 + .3 * t,
          alignment: Alignment.topLeft,
          origin: fitsAbove ? anchorAbove : lower,
          child: child,
        ),
      ),
      child: Padding(
        padding: .fromLTRB(8, top, 8, 8),
        child: CustomSingleChildLayout(
          delegate: TextSelectionToolbarLayoutDelegate(
            anchorAbove: above,
            anchorBelow: below,
            fitsAbove: fitsAbove,
          ),
          child: _region(
            DecoratedBox(
              decoration: ShapeDecoration(
                color: colors.surfaceBright,
                shape: const RoundedRectangleBorder(borderRadius: MuiRadius.xl),
                shadows: theme.elevations.high,
              ),
              child: ClipRRect(
                borderRadius: MuiRadius.xl,
                child: SizedBox(
                  height: _height,
                  child: SingleChildScrollView(
                    scrollDirection: .horizontal,
                    padding: const .symmetric(horizontal: _inset),
                    child: Row(
                      mainAxisSize: .min,
                      children: [
                        for (final (icon, label, onPressed) in items)
                          MInkWell(
                            onTap: onPressed,
                            borderRadius: MuiRadius.inside(
                              MuiRadius.xl,
                              _inset,
                            ),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 56,
                                minHeight: _height - _inset * 2,
                              ),
                              child: Padding(
                                padding: const .symmetric(horizontal: 6),
                                child: Column(
                                  mainAxisSize: .min,
                                  mainAxisAlignment: .center,
                                  spacing: 4,
                                  children: [
                                    Icon(icon, size: 20, color: foreground),
                                    Text(label, style: style),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
