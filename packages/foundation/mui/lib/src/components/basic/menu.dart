import 'dart:async';

import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

import '../../foundation/visible_focus_node.dart';

enum MMenuPurpose { context, dropdown }

sealed class MMenuEntry<T> {
  const factory MMenuEntry({
    required T value,
    required String label,
    IconData? icon,
    ShortcutActivator? shortcut,
    bool isDestructive,
    bool enabled,
    List<MMenuEntry<T>> submenu,
    VoidCallback? onSelected,
  }) = _Entry<T>;
  const MMenuEntry._();
  T get value;
  String get label => '';
  IconData? get icon => null;
  ShortcutActivator? get shortcut => null;
  bool get enabled => false;
  bool get isDestructive => false;
  List<MMenuEntry<T>> get submenu => const [];
  VoidCallback? get onSelected => null;
}

class MMenuDivider extends MMenuEntry<Never> {
  const MMenuDivider() : super._();
  @override
  Never get value => throw StateError('Divider has no value');
}

class _Entry<T> extends MMenuEntry<T> {
  @override
  final List<MMenuEntry<T>> submenu;
  @override
  final VoidCallback? onSelected;
  @override
  final T value;
  @override
  final String label;
  @override
  final IconData? icon;
  @override
  final ShortcutActivator? shortcut;

  @override
  final bool isDestructive;
  @override
  final bool enabled;

  const _Entry({
    required this.value,
    required this.label,
    this.icon,
    this.shortcut,
    this.submenu = const [],
    this.onSelected,
    this.isDestructive = false,
    this.enabled = true,
  }) : super._();
}

abstract final class MMenu {
  static Future<T?> show<T>({
    required BuildContext anchorContext,
    required List<MMenuEntry<T>> entries,
    T? selected,
    MMenuPurpose purpose = MMenuPurpose.dropdown,
  }) => _show(
    anchorContext,
    anchorContext,
    entries,
    selected,
    purpose,
  ).then(_complete<T>);
  static Future<T?> showAt<T>(
    BuildContext context,
    Offset globalPosition, {
    required List<MMenuEntry<T>> entries,
    T? selected,
    MMenuPurpose purpose = MMenuPurpose.context,
  }) => _show(
    context,
    globalPosition & Size.zero,
    entries,
    selected,
    purpose,
  ).then(_complete<T>);

  static T? _complete<T>(MMenuEntry<T>? entry) {
    entry?.onSelected?.call();
    return entry?.value;
  }

  static List<MMenuEntry<T>> _visible<T>(
    List<MMenuEntry<T>> entries,
    MMenuPurpose purpose,
    bool nested,
  ) {
    final result = <MMenuEntry<T>>[];
    var divider = false;
    for (final entry in entries) {
      if (entry is MMenuDivider) {
        divider = result.isNotEmpty;
        continue;
      }
      if (purpose == MMenuPurpose.context && !entry.enabled) continue;
      if (entry.submenu.isNotEmpty &&
          (nested || _visible(entry.submenu, purpose, true).isEmpty)) {
        continue;
      }
      if (divider) result.add(const MMenuDivider());
      divider = false;
      result.add(entry);
    }
    return result;
  }

  static Future<MMenuEntry<T>?> _show<T>(
    BuildContext context,
    Object anchor,
    List<MMenuEntry<T>> entries,
    T? selected,
    MMenuPurpose purpose, {
    bool nested = false,
  }) {
    final visible = _visible(entries, purpose, nested);
    if (visible.isEmpty) return Future.value();
    return MPopover.show<MMenuEntry<T>>(
      context,
      anchor: anchor,
      side: nested,
      touchMenuAnchor:
          !nested &&
          anchor is BuildContext &&
          context.theme.density.mode == MuiInputMode.touch,
      wrapSurface: false,
      builder: (_) => _MenuBody(
        entries: visible,
        selected: selected,
        purpose: purpose,
        nested: nested,
      ),
    );
  }
}

class MMenuButton<T> extends StatelessWidget {
  final List<MMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;
  final T? selected;
  final Widget child;
  final String? tooltip;

  const MMenuButton({
    super.key,
    required this.entries,
    required this.onSelected,
    required this.child,
    this.selected,
    this.tooltip,
  });

  Future<void> _open(BuildContext context) async {
    final result = await MMenu.show<T>(
      anchorContext: context,
      entries: entries,
      selected: selected,
    );
    if (result != null) onSelected(result);
  }

  @override
  Widget build(BuildContext context) {
    final button = MInkWell(
      onTap: () => _open(context),
      borderRadius: MuiRadius.lg,
      child: child,
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class _MenuBody<T> extends StatefulWidget {
  const _MenuBody({
    required this.entries,
    required this.selected,
    required this.purpose,
    required this.nested,
  });
  final List<MMenuEntry<T>> entries;
  final T? selected;
  final MMenuPurpose purpose;
  final bool nested;
  @override
  State<_MenuBody<T>> createState() => _MenuBodyState<T>();
}

class _MenuBodyState<T> extends State<_MenuBody<T>> {
  late final nodes = List.generate(
    widget.entries.length,
    (_) => visibleFocusNode(),
  );
  Timer? hover;
  bool submenuOpen = false;
  @override
  void dispose() {
    hover?.cancel();
    for (final node in nodes) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _activateEntry(int index) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final entry = widget.entries[index];
    if (!entry.enabled || submenuOpen) return;
    if (entry.submenu.isEmpty) {
      Navigator.of(context).pop(entry);
      return;
    }
    nodes[index].requestFocus();
    submenuOpen = true;
    final result = await MMenu._show(
      context,
      nodes[index].context!,
      entry.submenu,
      widget.selected,
      widget.purpose,
      nested: true,
    );
    submenuOpen = false;
    if (mounted && result != null) Navigator.of(context).pop(result);
  }

  KeyEventResult key(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final current = nodes.indexWhere((node) => node.hasFocus);
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft && widget.nested) {
      Navigator.pop(context);
      return .handled;
    }
    if (key == LogicalKeyboardKey.arrowRight &&
        current >= 0 &&
        widget.entries[current].submenu.isNotEmpty) {
      _activateEntry(current);
      return .handled;
    }
    final letter = event.character?.toLowerCase();
    final up = key == LogicalKeyboardKey.arrowUp;
    final arrow = up || key == LogicalKeyboardKey.arrowDown;
    if (!arrow && (letter == null || letter.trim().isEmpty)) return .ignored;
    for (var step = 1; step <= nodes.length; step++) {
      final index = (current + (up ? -step : step)) % nodes.length;
      final entry = widget.entries[index];
      if (entry.enabled &&
          (arrow || entry.label.toLowerCase().startsWith(letter!))) {
        nodes[index].requestFocus();
        return .handled;
      }
    }
    return .ignored;
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    final selected = entries.indexWhere(
      (entry) => entry is! MMenuDivider && entry.value == widget.selected,
    );
    final first =
        widget.purpose == MMenuPurpose.dropdown &&
            selected >= 0 &&
            entries[selected].enabled
        ? selected
        : entries.indexWhere((entry) => entry.enabled);
    final icons = entries.any((entry) => entry.icon != null);
    final pointer = context.theme.density.mode == MuiInputMode.pointer;
    final radius = BorderRadius.circular(context.theme.containerRadius(.group));
    return Focus(
      canRequestFocus: false,
      onKeyEvent: key,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: pointer ? context.theme.elevations.high : null,
        ),
        child: Material(
          type: .card,
          color: context.theme.colors.surfaceContainerHigh,
          elevation: pointer ? 0 : 8,
          shadowColor: context.theme.colors.shadow.withValues(alpha: 0.24),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: pointer
                ? BorderSide.none
                : BorderSide(
                    color: context.theme.colors.outlineVariant,
                    width: context.theme.borders.hairline,
                  ),
          ),
          clipBehavior: .antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 168, maxWidth: 320),
            child: IntrinsicWidth(
              child: SingleChildScrollView(
                padding: .all(pointer ? 4 : 6),
                child: Column(
                  mainAxisSize: .min,
                  crossAxisAlignment: .stretch,
                  children: [
                    for (final (index, entry) in entries.indexed)
                      if (entry is MMenuDivider)
                        const MDivider(space: 1)
                      else
                        MouseRegion(
                          onEnter: (_) {
                            hover?.cancel();
                            if (entry.enabled && entry.submenu.isNotEmpty) {
                              hover = Timer(
                                const Duration(milliseconds: 150),
                                () => _activateEntry(index),
                              );
                            }
                          },
                          onExit: (_) => hover?.cancel(),
                          child: _MMenuItem(
                            entry: entry,
                            selected: index == selected,
                            showLeadingSlot: icons,
                            showTrailingSlot: selected >= 0,
                            autofocus: index == first,
                            focusNode: nodes[index],
                            showShortcut:
                                widget.purpose != MMenuPurpose.context ||
                                context.theme.raw.platform !=
                                    TargetPlatform.macOS,
                            onTap: () => _activateEntry(index),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MMenuItem<T> extends StatelessWidget {
  final MMenuEntry<T> entry;
  final bool selected;
  final bool showLeadingSlot;
  final bool showTrailingSlot;
  final bool autofocus;
  final FocusNode focusNode;
  final bool showShortcut;
  final VoidCallback onTap;

  const _MMenuItem({
    required this.entry,
    required this.selected,
    required this.showLeadingSlot,
    required this.showTrailingSlot,
    required this.autofocus,
    required this.focusNode,
    required this.showShortcut,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final pointer = context.theme.density.mode == MuiInputMode.pointer;
    final double inset = pointer ? 4 : 6;
    final Color fg;
    if (!entry.enabled) {
      fg = scheme.onSurface.withValues(
        alpha: context.theme.states.disabledOpacity,
      );
    } else if (entry.isDestructive) {
      fg = scheme.error;
    } else if (selected) {
      fg = scheme.onSecondaryContainer;
    } else {
      fg = scheme.onSurface;
    }

    return Padding(
      padding: const .symmetric(vertical: 2),
      child: Material(
        color: selected ? scheme.secondaryContainer : Colors.transparent,
        borderRadius: MuiRadius.inside(
          BorderRadius.circular(context.theme.containerRadius(.group)),
          inset,
        ),
        clipBehavior: .antiAlias,
        child: MInkWell(
          autofocus: autofocus,
          focusNode: focusNode,
          onTap: entry.enabled ? onTap : null,
          child: Container(
            constraints: BoxConstraints(
              minHeight: context.theme.density.menuItemMin,
            ),
            padding: .fromLTRB(
              showLeadingSlot ? 12 : 14,
              pointer ? 4 : 10,
              12,
              pointer ? 4 : 10,
            ),
            child: Row(
              children: [
                if (showLeadingSlot) ...[
                  SizedBox(
                    width: 20,
                    child: entry.icon != null
                        ? Icon(entry.icon, size: 19, color: fg)
                        : null,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    entry.label,
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: context.theme.typography.bodyMedium.emphasized
                        .withColor(fg),
                  ),
                ),
                if (entry.shortcut case final shortcut? when showShortcut) ...[
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Text(
                      MShortcuts.labelOf(
                        shortcut,
                        platform: context.theme.raw.platform,
                      ),
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: context.theme.typography.bodySmall.withColor(
                        entry.enabled ? scheme.onSurfaceVariant : fg,
                      ),
                    ),
                  ),
                ],
                if (entry.submenu.isNotEmpty)
                  Icon(LucideIcons.chevronRight, size: 16, color: fg),
                if (showTrailingSlot) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 18,
                    child: selected
                        ? Icon(LucideIcons.check, size: 18, color: fg)
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
