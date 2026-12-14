import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

import 'package:mui/src/components/overlays/menu_panel.dart';

class MTextSelectionMenu extends StatelessWidget {
  const MTextSelectionMenu({
    super.key,
    required this.anchorAbove,
    this.anchorBelow,
    required this.items,
    required this.onDismiss,
    this.groupId = EditableText,
    this._isComposing,
  });

  final Offset anchorAbove;
  final Offset? anchorBelow;
  final List<(IconData, String, VoidCallback?)> items;
  final VoidCallback onDismiss;
  final Object groupId;
  final bool Function()? _isComposing;

  static Widget editable(EditableTextState state) {
    if (SystemContextMenu.isSupportedByField(state)) {
      return SystemContextMenu.editableText(editableTextState: state);
    }
    return MTextSelectionMenu.buttonItems(
      state.context,
      anchors: state.contextMenuAnchors,
      buttons: state.contextMenuButtonItems,
      groupId: state.widget.groupId,
      isComposing: () {
        final value = state.widget.controller.value;
        return value.isComposingRangeValid && !value.composing.isCollapsed;
      },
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
    bool Function()? isComposing,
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
      isComposing: isComposing,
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
  static const _gap = 18.0, _minHeight = 68.0, _inset = 6.0;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    if (context.theme.density.mode == MuiDensityMode.pointer) {
      return CustomSingleChildLayout(
        delegate: DesktopTextSelectionToolbarLayoutDelegate(
          anchor: anchorAbove,
        ),
        child: _region(
          _PointerSelectionMenu(
            items: items,
            onDismiss: onDismiss,
            isComposing: _isComposing,
          ),
        ),
      );
    }
    final bottomInset =
        math.max(
          MediaQuery.paddingOf(context).bottom,
          MediaQuery.viewInsetsOf(context).bottom,
        ) +
        8;
    final lower = anchorBelow ?? anchorAbove;
    final theme = context.theme;
    final colors = theme.colors,
        foreground = colors.text,
        top = MediaQuery.paddingOf(context).top + 8,
        above = anchorAbove - Offset(8, top + _gap),
        below = lower - Offset(8, top - _gap);
    final style = theme.typography.labelSmall.withColor(foreground);
    final scaledLabel = MediaQuery.textScalerOf(context)
        .scale((style.fontSize ?? 11) * (style.height ?? 1.2));
    final estimatedHeight = math.max(
      _minHeight,
      _inset * 2 + 8 + 20 + 4 + scaledLabel,
    );
    final radius = theme.containerBorderRadius(.group);
    final fitsAbove = above.dy >= estimatedHeight;
    return Padding(
      padding: .fromLTRB(8, top, 8, bottomInset),
      child: CustomSingleChildLayout(
        delegate: _TouchToolbarLayout(
          anchorAbove: above,
          anchorBelow: below,
          fitsAbove: fitsAbove,
        ),
        child: _ToolbarTransition(
          alignment: fitsAbove ? Alignment.bottomCenter : Alignment.topCenter,
          child: _region(
            DecoratedBox(
              decoration: MuiShape.decoration(
                color: colors.raised,
                borderRadius: radius,
                shadows: theme.elevations.high,
              ),
              child: MClip(
                borderRadius: radius,
                child: MuiRadiusScope(
                  radius: radius,
                  child: SingleChildScrollView(
                    scrollDirection: .horizontal,
                    padding: const .all(_inset),
                    child: Row(
                      mainAxisSize: .min,
                      children: [
                        for (final (icon, label, onPressed) in items)
                          MInkWell(
                            onTap: onPressed,
                            borderRadius: MuiRadius.inside(radius, _inset),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 56,
                                minHeight: _minHeight - _inset * 2,
                              ),
                              child: Padding(
                                padding: const .symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                child: Column(
                                  mainAxisSize: .min,
                                  mainAxisAlignment: .center,
                                  spacing: 4,
                                  children: [
                                    Icon(icon, size: 20, color: foreground),
                                    Text(
                                      label,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: style,
                                    ),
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

// Flutter positions below the anchor without checking the bottom edge.
class _TouchToolbarLayout extends TextSelectionToolbarLayoutDelegate {
  _TouchToolbarLayout({
    required super.anchorAbove,
    required super.anchorBelow,
    required super.fitsAbove,
  });

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final position = super.getPositionForChild(size, childSize);
    return Offset(
      position.dx,
      math.min(position.dy, size.height - childSize.height),
    );
  }
}

class _ToolbarTransition extends StatefulWidget {
  const _ToolbarTransition({required this.alignment, required this.child});
  final Alignment alignment;
  final Widget child;

  @override
  State<_ToolbarTransition> createState() => _ToolbarTransitionState();
}

class _ToolbarTransitionState extends State<_ToolbarTransition>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  late final _fade = _controller.drive(CurveTween(curve: Curves.easeOutCubic));
  late final _scale = _fade.drive(Tween(begin: .7, end: 1.0));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final duration = context.motion(const Duration(milliseconds: 180));
    if (duration == Duration.zero) {
      _controller.value = 1;
    } else if (_controller.isDismissed) {
      _controller.duration = duration;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: ScaleTransition(
      scale: _scale,
      alignment: widget.alignment,
      child: widget.child,
    ),
  );
}

class _PointerSelectionMenu extends StatefulWidget {
  const _PointerSelectionMenu({
    required this.items,
    required this.onDismiss,
    required this.isComposing,
  });

  final bool Function()? isComposing;

  final List<(IconData, String, VoidCallback?)> items;
  final VoidCallback onDismiss;

  @override
  State<_PointerSelectionMenu> createState() => _PointerSelectionMenuState();
}

class _PointerSelectionMenuState extends State<_PointerSelectionMenu> {
  final _rowKeys = <GlobalKey>[];
  int? _highlighted;

  void _syncRowKeys() {
    while (_rowKeys.length < widget.items.length) {
      _rowKeys.add(GlobalKey());
    }
    if (_rowKeys.length > widget.items.length) {
      _rowKeys.length = widget.items.length;
    }
  }

  @override
  void initState() {
    super.initState();
    _syncRowKeys();
    FocusManager.instance.addEarlyKeyEventHandler(_handleKey);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void didUpdateWidget(_PointerSelectionMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRowKeys();
    final current = _highlighted;
    if (current != null &&
        (current >= widget.items.length || widget.items[current].$3 == null)) {
      _highlighted = null;
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_handleKey);
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    super.dispose();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (FocusManager.instance.primaryFocus != null) return false;
    return _handleKey(event) == KeyEventResult.handled;
  }

  KeyEventResult _handleKey(KeyEvent event) {
    if (widget.isComposing?.call() ?? false) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) widget.onDismiss();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final index = _highlighted;
      if (index == null || index >= widget.items.length) {
        return KeyEventResult.ignored;
      }
      final action = widget.items[index].$3;
      if (action == null) return KeyEventResult.ignored;
      if (event is KeyDownEvent) action();
      return KeyEventResult.handled;
    }
    final enabled = [
      for (var i = 0; i < widget.items.length; i++)
        if (widget.items[i].$3 != null) i,
    ];
    if (enabled.isEmpty) return KeyEventResult.ignored;
    int? next;
    if (key == LogicalKeyboardKey.home) {
      next = enabled.first;
    } else if (key == LogicalKeyboardKey.end) {
      next = enabled.last;
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      final down = key == LogicalKeyboardKey.arrowDown;
      final current = _highlighted;
      if (current == null) {
        next = down ? enabled.first : enabled.last;
      } else {
        final pos = enabled.indexOf(current);
        next = pos < 0
            ? (down ? enabled.first : enabled.last)
            : enabled[(pos + (down ? 1 : -1)) % enabled.length];
      }
    }
    if (next == null) return KeyEventResult.ignored;
    if (_highlighted != next) {
      final target = next;
      setState(() => _highlighted = target);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || target >= _rowKeys.length) return;
        final ctx = _rowKeys[target].currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.5);
      });
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => MenuPanel(
    children: [
      for (final (index, (icon, label, action)) in widget.items.indexed)
        MouseRegion(
          onHover: (event) {
            if (event.kind == PointerDeviceKind.mouse &&
                action != null &&
                _highlighted != index) {
              setState(() => _highlighted = index);
            }
          },
          onExit: (_) {
            if (_highlighted == index) setState(() => _highlighted = null);
          },
          child: MenuPanelRow(
            key: _rowKeys[index],
            highlighted: index == _highlighted,
            entry: MMenuEntry(
              value: label,
              label: label,
              icon: icon,
              enabled: action != null,
            ),
            onTap: action,
          ),
        ),
    ],
  );
}
