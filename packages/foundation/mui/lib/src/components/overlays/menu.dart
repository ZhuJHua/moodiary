import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

import '../../foundation/visible_focus_node.dart';
import 'menu_panel.dart';
import 'popover.dart' show showPopoverRoute;

enum _MenuPurpose { context, dropdown }

bool _hasMenuModifier() {
  final keyboard = HardwareKeyboard.instance;
  return keyboard.isMetaPressed ||
      keyboard.isControlPressed ||
      keyboard.isAltPressed;
}

int? _nextMenuNavigationIndex<T>(
  List<MMenuEntry<T>> entries, {
  required LogicalKeyboardKey key,
  required int current,
  int? initialWhenUnfocused,
}) {
  final enabled = [
    for (var index = 0; index < entries.length; index++)
      if (entries[index].enabled) index,
  ];
  if (enabled.isEmpty) return null;
  if (key == LogicalKeyboardKey.home) return enabled.first;
  if (key == LogicalKeyboardKey.end) return enabled.last;
  if (key != LogicalKeyboardKey.arrowDown &&
      key != LogicalKeyboardKey.arrowUp) {
    return null;
  }
  final down = key == LogicalKeyboardKey.arrowDown;
  if (current < 0) {
    return initialWhenUnfocused ?? (down ? enabled.first : enabled.last);
  }
  final position = enabled.indexOf(current);
  if (position < 0) {
    if (down) {
      return enabled.firstWhere(
        (index) => index > current,
        orElse: () => enabled.first,
      );
    }
    return enabled.lastWhere(
      (index) => index < current,
      orElse: () => enabled.last,
    );
  }
  return enabled[(position + (down ? 1 : -1)) % enabled.length];
}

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

/// Routes keys from the focused editor or anchor to its open menu panel.
class MMenuPanelController extends MenuController {
  KeyEventResult Function(KeyEvent)? _handleKey;

  KeyEventResult handleKey(KeyEvent event) => isOpen
      ? _handleKey?.call(event) ?? KeyEventResult.ignored
      : KeyEventResult.ignored;
}

abstract final class MMenu {
  /// A non-focusable panel for an editor-owned anchor and overlay.
  static Widget panel<T>({
    required List<MMenuEntry<T>> entries,
    required T selected,
    required MMenuPanelController controller,
  }) {
    assert(
      entries.every((entry) => entry.submenu.isEmpty),
      'MMenu.panel supports leaf entries and dividers only.',
    );
    return _AnchoredPanel(
      entries: entries,
      selected: selected,
      controller: controller,
    );
  }

  static Future<T?> show<T>(
    BuildContext context, {
    required List<MMenuEntry<T>> entries,
    T? selected,
  }) => _show(
    context,
    .widget(context),
    entries,
    selected,
    _MenuPurpose.dropdown,
  ).then(_complete<T>);
  static Future<T?> showAt<T>(
    BuildContext context,
    Offset globalPosition, {
    required List<MMenuEntry<T>> entries,
    T? selected,
  }) => _show(
    context,
    .rect(globalPosition & Size.zero),
    entries,
    selected,
    _MenuPurpose.context,
  ).then(_complete<T>);

  static T? _complete<T>(MMenuEntry<T>? entry) {
    entry?.onSelected?.call();
    return entry?.value;
  }

  static List<MMenuEntry<T>> _visible<T>(
    List<MMenuEntry<T>> entries,
    _MenuPurpose purpose,
    bool nested,
  ) {
    final result = <MMenuEntry<T>>[];
    var divider = false;
    for (final entry in entries) {
      if (entry is MMenuDivider) {
        divider = result.isNotEmpty;
        continue;
      }
      if (purpose == _MenuPurpose.context && !entry.enabled) continue;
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
    MOverlayAnchor anchor,
    List<MMenuEntry<T>> entries,
    T? selected,
    _MenuPurpose purpose, {
    GlobalKey? submenu,
    VoidCallback? onBarrierTap,
  }) {
    final nested = submenu != null;
    final visible = _visible(entries, purpose, nested);
    if (visible.isEmpty) return Future.value();
    return showPopoverRoute<MMenuEntry<T>>(
      context,
      anchor: anchor,
      side: nested,
      onBarrierTap: onBarrierTap,
      touchMenuAnchor:
          !nested &&
          purpose == _MenuPurpose.dropdown &&
          context.theme.density.mode == MuiDensityMode.touch,
      builder: (_) => _MenuBody(
        entries: visible,
        selected: selected,
        purpose: purpose,
        submenu: submenu,
      ),
    );
  }
}

class _AnchoredPanel<T> extends StatefulWidget {
  const _AnchoredPanel({
    required this.entries,
    required this.selected,
    required this.controller,
  });
  final List<MMenuEntry<T>> entries;
  final T selected;
  final MMenuPanelController controller;

  @override
  State<_AnchoredPanel<T>> createState() => _AnchoredPanelState<T>();
}

class _AnchoredPanelState<T> extends State<_AnchoredPanel<T>> {
  final _highlight = GlobalKey();
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.entries.indexWhere(
      (entry) => entry.enabled && entry.value == widget.selected,
    );
    if (_index < 0) {
      _index = widget.entries.indexWhere((entry) => entry.enabled);
    }
    widget.controller._handleKey = _handleKey;
    _reveal();
  }

  @override
  void didUpdateWidget(_AnchoredPanel<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller._handleKey = null;
      widget.controller._handleKey = _handleKey;
    }
  }

  @override
  void dispose() {
    widget.controller._handleKey = null;
    super.dispose();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final row = _highlight.currentContext;
    if (row != null) Scrollable.ensureVisible(row, alignment: 0.5);
  });

  void _choose(MMenuEntry<T> entry) {
    widget.controller.close();
    entry.onSelected?.call();
  }

  KeyEventResult _handleKey(KeyEvent event) {
    if (_hasMenuModifier()) return .ignored;
    if (event is KeyUpEvent) return .handled;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.tab) {
      widget.controller.close();
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent &&
          _index >= 0 &&
          _index < widget.entries.length &&
          widget.entries[_index].enabled) {
        _choose(widget.entries[_index]);
      }
    } else {
      final next = _nextMenuNavigationIndex(
        widget.entries,
        key: key,
        current: _index,
      );
      if (next != null) {
        setState(() => _index = next);
        _reveal();
      }
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    child: MenuPanel(
      children: [
        for (final (index, entry) in widget.entries.indexed)
          if (entry is MMenuDivider)
            const MDivider()
          else
            MouseRegion(
              onHover: (event) {
                if (event.kind == PointerDeviceKind.mouse &&
                    entry.enabled &&
                    index != _index) {
                  setState(() => _index = index);
                }
              },
              child: MenuPanelRow<T>(
                key: index == _index ? _highlight : null,
                entry: entry,
                selected: entry.value == widget.selected,
                highlighted: index == _index,
                showLeadingSlot: false,
                showTrailingSlot: true,
                onTap: () => _choose(entry),
              ),
            ),
      ],
    ),
  );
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
      context,
      entries: entries,
      selected: selected,
    );
    if (result != null) onSelected(result);
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      MuiRadius.forHeight(context.theme.density.controlMd),
    );
    final button = MInkWell(
      onTap: () => _open(context),
      borderRadius: radius,
      child: child,
    );
    if (tooltip == null) return button;
    return MTooltip(message: tooltip!, child: button);
  }
}

class _MenuBody<T> extends StatefulWidget {
  const _MenuBody({
    required this.entries,
    required this.selected,
    required this.purpose,
    required this.submenu,
  });
  final List<MMenuEntry<T>> entries;
  final T? selected;
  final _MenuPurpose purpose;

  /// Keys the panel when a parent menu opened this one.
  final GlobalKey? submenu;
  @override
  State<_MenuBody<T>> createState() => _MenuBodyState<T>();
}

class _MenuBodyState<T> extends State<_MenuBody<T>> {
  late final nodes = List.generate(
    widget.entries.length,
    (_) => visibleFocusNode(),
  );
  late final selected = widget.entries.indexWhere(
    (entry) => entry is! MMenuDivider && entry.value == widget.selected,
  );
  late final first =
      widget.purpose == _MenuPurpose.dropdown &&
          selected >= 0 &&
          widget.entries[selected].enabled
      ? selected
      : widget.entries.indexWhere((entry) => entry.enabled);

  /// A menu opened with the mouse starts with no active row, so Enter does
  /// nothing and the first arrow key lands on the first row.
  late final bool byMouse;
  late final bool showShortcut;
  bool ready = false;
  final submenu = GlobalKey();
  Timer? hover;
  int? open;
  int? pending;
  int? next;
  Offset? down;
  bool dismissed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ready) return;
    ready = true;
    final input = MInputScope.maybeOf(context);
    byMouse =
        input != null &&
        input.pointerKind == MPointerKind.mouse &&
        !input.focusVisible;
    showShortcut =
        input != null &&
        (input.pointerKind == MPointerKind.mouse || input.focusVisible) &&
        (widget.purpose != _MenuPurpose.context ||
            context.theme.platform != TargetPlatform.macOS);
    if (byMouse && first >= 0 && first == selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          nodes[first].context?.findRenderObject()?.showOnScreen();
        }
      });
    }
  }

  @override
  void dispose() {
    hover?.cancel();
    if (open != null) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_trackPointer);
    }
    for (final node in nodes) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _activateEntry(int index) async {
    hover?.cancel();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final entry = widget.entries[index];
    if (!entry.enabled || open != null) return;
    if (entry.submenu.isEmpty) {
      Navigator.of(context).pop(entry);
      return;
    }
    nodes[index].requestFocus();
    setState(() => open = index);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_trackPointer);
    final result = await MMenu._show(
      context,
      .widget(nodes[index].context!),
      entry.submenu,
      widget.selected,
      widget.purpose,
      submenu: submenu,
      onBarrierTap: _barrierTap,
    );
    if (!mounted) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_trackPointer);
    hover?.cancel();
    pending = null;
    setState(() => open = null);
    if (result != null || dismissed) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(result);
      }
      return;
    }
    final target = next;
    next = null;
    if (target != null) unawaited(_activateEntry(target));
  }

  static bool _covers(BuildContext? context, Offset position) {
    final box = context?.findRenderObject();
    return box is RenderBox &&
        (Offset.zero & box.size).contains(box.globalToLocal(position));
  }

  int _rowAt(Offset position) =>
      nodes.indexWhere((node) => _covers(node.context, position));

  /// The submenu's barrier also covers this menu, whose rows stay clickable.
  void _barrierTap() {
    hover?.cancel();
    final position = down;
    down = null;
    if (position != null && _covers(context, position)) {
      final row = _rowAt(position);
      if (row < 0 || row == open || !widget.entries[row].enabled) return;
      next = row;
    } else {
      dismissed = true;
    }
    Navigator.of(context).pop();
  }

  /// The submenu's barrier hides these rows from hover, so resting on another
  /// one is tracked here. The delay lets the pointer cross a row on its way to
  /// the submenu.
  void _trackPointer(PointerEvent event) {
    if (event is PointerDownEvent) down = event.position;
    if (event is! PointerHoverEvent || !mounted) return;
    final over = _covers(submenu.currentContext, event.position)
        ? -1
        : _rowAt(event.position);
    final target = over < 0 || over == open || !widget.entries[over].enabled
        ? null
        : over;
    if (target == pending) return;
    hover?.cancel();
    pending = target;
    if (target == null) return;
    hover = Timer(const Duration(milliseconds: 150), () {
      pending = null;
      final panel = submenu.currentContext;
      if (!mounted ||
          panel == null ||
          ModalRoute.of(panel)?.isCurrent != true) {
        return;
      }
      if (widget.entries[target].submenu.isNotEmpty) next = target;
      Navigator.of(context).pop();
    });
  }

  KeyEventResult key(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent || _hasMenuModifier()) return .ignored;
    final current = nodes.indexWhere((node) => node.hasFocus);
    final key = event.logicalKey;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final closeKey = rtl
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowLeft;
    final openKey = rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    if (key == closeKey && widget.submenu != null) {
      Navigator.pop(context);
      return .handled;
    }
    if (key == openKey &&
        current >= 0 &&
        widget.entries[current].submenu.isNotEmpty) {
      _activateEntry(current);
      return .handled;
    }
    final next = _nextMenuNavigationIndex(
      widget.entries,
      key: key,
      current: current,
      initialWhenUnfocused: first == selected && first >= 0 ? first : null,
    );
    if (next != null) {
      nodes[next].requestFocus();
      return .handled;
    }
    final letter = event.character?.toLowerCase();
    if (letter == null || letter.trim().isEmpty) return .ignored;
    for (var step = 1; step <= nodes.length; step++) {
      final index = (current + step) % nodes.length;
      final entry = widget.entries[index];
      if (entry.enabled && entry.label.toLowerCase().startsWith(letter)) {
        nodes[index].requestFocus();
        return .handled;
      }
    }
    return .ignored;
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    final icons = entries.any((entry) => entry.icon != null);
    return Focus(
      canRequestFocus: byMouse,
      autofocus: byMouse,
      skipTraversal: true,
      onKeyEvent: key,
      child: MenuPanel(
        key: widget.submenu,
        children: [
          for (final (index, entry) in entries.indexed)
            if (entry is MMenuDivider)
              const MDivider(space: 1)
            else
              MouseRegion(
                // Only a pointer that moves opens a submenu: closing one puts
                // a resting pointer back over its row.
                onHover: (event) {
                  if (entry.enabled &&
                      event.kind == PointerDeviceKind.mouse &&
                      !nodes[index].hasFocus) {
                    nodes[index].requestFocus();
                  }
                  if (hover?.isActive == true ||
                      !entry.enabled ||
                      entry.submenu.isEmpty) {
                    return;
                  }
                  hover = Timer(
                    const Duration(milliseconds: 150),
                    () => _activateEntry(index),
                  );
                },
                onExit: (_) {
                  if (open == null) hover?.cancel();
                },
                child: MenuPanelRow(
                  entry: entry,
                  selected: index == selected,
                  submenuOpen: index == open,
                  highlighted: open == null ? null : false,
                  showLeadingSlot: icons,
                  showSubmenu: entry.submenu.isNotEmpty,
                  showTrailingSlot: selected >= 0,
                  autofocus: !byMouse && index == first,
                  focusNode: nodes[index],
                  showShortcut: showShortcut,
                  onTap: () => _activateEntry(index),
                ),
              ),
        ],
      ),
    );
  }
}
