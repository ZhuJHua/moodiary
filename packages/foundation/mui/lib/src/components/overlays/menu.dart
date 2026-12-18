import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

import '../../foundation/input_mode.dart' show showInputFocus;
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
    String? subtitle,
    String? trailingText,
    IconData? icon,
    ShortcutActivator? shortcut,
    bool isDestructive,
    bool enabled,
    bool? selected,
    bool checkOnly,
    bool closeOnSelect,
    List<MMenuEntry<T>> submenu,
    VoidCallback? onSelected,
  }) = _Entry<T>;
  const MMenuEntry._();
  T get value;
  String get label => '';
  String? get subtitle => null;
  String? get trailingText => null;
  IconData? get icon => null;
  ShortcutActivator? get shortcut => null;
  bool get enabled => false;
  bool get isDestructive => false;
  bool? get selected => null;

  /// On pointer layouts, use just a check for independent setting groups.
  bool get checkOnly => false;
  bool get closeOnSelect => true;
  List<MMenuEntry<T>> get submenu => const [];
  VoidCallback? get onSelected => null;
}

class MMenuDivider extends MMenuEntry<Never> {
  const MMenuDivider() : super._();
  @override
  Never get value => throw StateError('Divider has no value');
}

/// Non-interactive section caption rendered inside an [MMenu].
class MMenuHeader extends MMenuEntry<Never> {
  const MMenuHeader(this.label) : super._();
  @override
  final String label;
  @override
  Never get value => throw StateError('Header has no value');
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
  final String? subtitle;
  @override
  final String? trailingText;
  @override
  final IconData? icon;
  @override
  final ShortcutActivator? shortcut;

  @override
  final bool isDestructive;
  @override
  final bool enabled;
  @override
  final bool? selected;
  @override
  final bool checkOnly;
  @override
  final bool closeOnSelect;

  const _Entry({
    required this.value,
    required this.label,
    this.subtitle,
    this.trailingText,
    this.icon,
    this.shortcut,
    this.submenu = const [],
    this.onSelected,
    this.isDestructive = false,
    this.enabled = true,
    this.selected,
    this.checkOnly = false,
    this.closeOnSelect = true,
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
    String? title,
    bool alignEnd = false,
  }) => _show(
    context,
    .widget(context),
    entries,
    selected,
    _MenuPurpose.dropdown,
    title: title,
    alignEnd: alignEnd,
  ).then(_complete<T>);

  /// Opens a stateful anchored menu whose entries rebuild when `rebuild` is
  /// called, useful for multi-group selection menus where entries set
  /// `closeOnSelect: false` and explicit `selected` states.
  static Future<T?> showBuilder<T>(
    BuildContext context, {
    required List<MMenuEntry<T>> Function(
      BuildContext context,
      VoidCallback rebuild,
    )
    builder,
    T? selected,
    String? title,
    bool alignEnd = false,
  }) {
    final initial = _visible(
      builder(context, _noop),
      _MenuPurpose.dropdown,
      false,
    );
    if (initial.isEmpty) return Future.value();
    return showPopoverRoute<MMenuEntry<T>>(
      context,
      anchor: .widget(context),
      alignEnd: alignEnd,
      touchMenuAnchor: context.theme.density.mode == MuiDensityMode.touch,
      springMenu: true,
      builder: (_) => _MenuBody<T>(
        entries: const [],
        entriesBuilder: builder,
        selected: selected,
        title: title,
        purpose: _MenuPurpose.dropdown,
        submenu: null,
      ),
    ).then(_complete<T>);
  }

  static void _noop() {}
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
    MMenuHeader? header;
    for (final entry in entries) {
      if (entry is MMenuDivider) {
        header = null;
        divider = result.isNotEmpty;
        continue;
      }
      if (entry is MMenuHeader) {
        if (entry.label.isNotEmpty) header = entry;
        continue;
      }
      if (purpose == _MenuPurpose.context && !entry.enabled) continue;
      if (entry.submenu.isNotEmpty &&
          (nested || _visible(entry.submenu, purpose, true).isEmpty)) {
        continue;
      }
      if (divider) result.add(const MMenuDivider());
      if (header != null) result.add(header);
      divider = false;
      header = null;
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
    String? title,
    bool alignEnd = false,
    GlobalKey? submenu,
    _SubmenuEntries<T>? submenuEntries,
    VoidCallback? onBarrierTap,
  }) {
    final nested = submenu != null;
    final visible = _visible(entries, purpose, nested);
    if (visible.isEmpty) return Future.value();
    return showPopoverRoute<MMenuEntry<T>>(
      context,
      anchor: anchor,
      side: nested,
      alignEnd: alignEnd,
      onBarrierTap: onBarrierTap,
      touchMenuAnchor:
          !nested &&
          purpose == _MenuPurpose.dropdown &&
          context.theme.density.mode == MuiDensityMode.touch,
      springMenu: true,
      builder: (_) => _MenuBody(
        entries: visible,
        submenuEntries: submenuEntries,
        selected: selected,
        title: title,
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
          else if (entry is MMenuHeader)
            MenuPanelHeader(
              label: entry.label,
              afterDivider:
                  index > 0 && widget.entries[index - 1] is MMenuDivider,
            )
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

final class _SubmenuEntries<T> {
  _SubmenuEntries(this._entries);

  List<MMenuEntry<T>> _entries;
  VoidCallback? _listener;

  List<MMenuEntry<T>> get entries => _entries;

  void update(List<MMenuEntry<T>> entries) {
    _entries = entries;
    _listener?.call();
  }

  void attach(VoidCallback listener) => _listener = listener;

  void detach(VoidCallback listener) {
    if (_listener == listener) _listener = null;
  }
}

class _MenuBody<T> extends StatefulWidget {
  const _MenuBody({
    required this.entries,
    this.entriesBuilder,
    this.submenuEntries,
    required this.selected,
    this.title,
    required this.purpose,
    required this.submenu,
  });
  final List<MMenuEntry<T>> entries;
  final List<MMenuEntry<T>> Function(
    BuildContext context,
    VoidCallback rebuild,
  )?
  entriesBuilder;
  final _SubmenuEntries<T>? submenuEntries;
  final T? selected;
  final String? title;
  final _MenuPurpose purpose;

  /// Keys the panel when a parent menu opened this one.
  final GlobalKey? submenu;
  @override
  State<_MenuBody<T>> createState() => _MenuBodyState<T>();
}

class _MenuBodyState<T> extends State<_MenuBody<T>> {
  final _menuFocus = FocusNode();
  final List<FocusNode> nodes = [];
  final List<FocusNode> _staleNodes = [];
  List<MMenuEntry<T>> _entries = const [];
  int _initialFocus = -1;

  /// A menu opened with the mouse starts with no active row, so Enter does
  /// nothing and the first arrow key lands on the first row.
  late final bool byMouse;
  late final bool showShortcut;
  bool ready = false;
  bool _postFrameScheduled = false;
  int? _restoreFocusIndex;
  GlobalKey? _submenuKey;
  _SubmenuEntries<T>? _submenuEntries;
  T? _openSubmenuValue;
  String? _openSubmenuLabel;
  List<MMenuEntry<T>>? _pendingSubmenuUpdate;
  bool _closeSubmenuAfterFrame = false;
  Timer? hover;
  int? open;
  int? pending;
  int? next;
  Offset? down;
  bool dismissed = false;

  bool _isEntrySelected(MMenuEntry<T> entry) =>
      entry is _Entry<T> &&
      (entry.selected ?? (entry.value == widget.selected));

  @override
  void initState() {
    super.initState();
    widget.submenuEntries?.attach(_rebuild);
  }

  @override
  void didUpdateWidget(covariant _MenuBody<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.submenuEntries != widget.submenuEntries) {
      oldWidget.submenuEntries?.detach(_rebuild);
      widget.submenuEntries?.attach(_rebuild);
    }
  }

  void _syncNodes(int count) {
    while (nodes.length < count) {
      nodes.add(visibleFocusNode());
    }
    while (nodes.length > count) {
      _staleNodes.add(nodes.removeLast());
    }
    if (_staleNodes.isNotEmpty) _schedulePostFrame();
  }

  int? _nearestEnabled(int target) {
    int? best;
    var bestDistance = 0;
    for (var i = 0; i < _entries.length; i++) {
      if (!_entries[i].enabled) continue;
      final distance = (i - target).abs();
      if (best == null || distance < bestDistance) {
        bestDistance = distance;
        best = i;
      }
    }
    return best;
  }

  void _schedulePostFrame() {
    if (_postFrameScheduled) return;
    _postFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _postFrameScheduled = false;
      final stale = List<FocusNode>.of(_staleNodes);
      _staleNodes.clear();
      if (mounted) {
        if (_closeSubmenuAfterFrame) {
          _closeSubmenuAfterFrame = false;
          _pendingSubmenuUpdate = null;
          final panel = _submenuKey?.currentContext;
          if (panel != null && ModalRoute.of(panel)?.isCurrent == true) {
            Navigator.of(panel).pop();
          }
        } else if (_pendingSubmenuUpdate case final updated?) {
          _pendingSubmenuUpdate = null;
          _submenuEntries?.update(updated);
        }
        final restoreTarget = _restoreFocusIndex;
        _restoreFocusIndex = null;
        if (restoreTarget != null &&
            open == null &&
            !nodes.any((node) => node.hasFocus)) {
          final fallback = _nearestEnabled(restoreTarget);
          final keyboardActive =
              !byMouse || (MInputScope.maybeOf(context)?.focusVisible ?? false);
          if (fallback != null && keyboardActive) {
            nodes[fallback].requestFocus();
          } else if (_menuFocus.canRequestFocus) {
            _menuFocus.requestFocus();
          }
        }
      }
      for (final node in stale) {
        node.dispose();
      }
    });
  }

  int? _findOpenSubmenuIndex() {
    final currentOpen = open;
    if (currentOpen != null &&
        currentOpen < _entries.length &&
        _entries[currentOpen].enabled &&
        _entries[currentOpen].submenu.isNotEmpty &&
        _entries[currentOpen].value == _openSubmenuValue &&
        _entries[currentOpen].label == _openSubmenuLabel) {
      return currentOpen;
    }
    if (_openSubmenuValue != null) {
      final byValue = _entries.indexWhere(
        (entry) =>
            entry.enabled &&
            entry.submenu.isNotEmpty &&
            entry.value == _openSubmenuValue,
      );
      if (byValue >= 0) return byValue;
    }
    final byLabel = _entries.indexWhere(
      (entry) =>
          entry.enabled &&
          entry.submenu.isNotEmpty &&
          entry.label == _openSubmenuLabel,
    );
    return byLabel >= 0 ? byLabel : null;
  }

  void _rebuild() {
    if (!mounted) return;
    hover?.cancel();
    pending = null;
    next = null;
    setState(() {});
  }

  void _resolveEntries(BuildContext context) {
    final focusedIndex = nodes.indexWhere((node) => node.hasFocus);
    _entries = widget.entriesBuilder != null
        ? MMenu._visible(
            widget.entriesBuilder!(context, _rebuild),
            widget.purpose,
            widget.submenu != null,
          )
        : widget.submenuEntries != null
        ? MMenu._visible(
            widget.submenuEntries!.entries,
            widget.purpose,
            widget.submenu != null,
          )
        : widget.entries;
    _syncNodes(_entries.length);
    if (ready && focusedIndex >= 0) {
      final stillFocusable =
          focusedIndex < _entries.length && _entries[focusedIndex].enabled;
      if (!stillFocusable) {
        _restoreFocusIndex = focusedIndex;
        _schedulePostFrame();
      }
    }
    if (ready && open != null && _submenuEntries != null) {
      final matched = _findOpenSubmenuIndex();
      if (matched == null) {
        _closeSubmenuAfterFrame = true;
        _pendingSubmenuUpdate = null;
        _schedulePostFrame();
      } else {
        open = matched;
        final nextSubmenu = _entries[matched].submenu;
        if (!identical(nextSubmenu, _submenuEntries!.entries)) {
          _closeSubmenuAfterFrame = false;
          _pendingSubmenuUpdate = nextSubmenu;
          _schedulePostFrame();
        }
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ready) return;
    ready = true;
    _resolveEntries(context);
    final selectedIndex = _entries.indexWhere(_isEntrySelected);
    _initialFocus =
        widget.purpose == _MenuPurpose.dropdown &&
            selectedIndex >= 0 &&
            _entries[selectedIndex].enabled
        ? selectedIndex
        : _entries.indexWhere((entry) => entry.enabled);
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
    if (byMouse && _initialFocus >= 0 && _initialFocus == selectedIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _initialFocus < nodes.length) {
          nodes[_initialFocus].context?.findRenderObject()?.showOnScreen();
        }
      });
    }
  }

  @override
  void dispose() {
    widget.submenuEntries?.detach(_rebuild);
    hover?.cancel();
    if (open != null) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_trackPointer);
    }
    _submenuKey = null;
    _submenuEntries = null;
    _menuFocus.dispose();
    for (final node in nodes) {
      node.dispose();
    }
    for (final node in _staleNodes) {
      node.dispose();
    }
    _staleNodes.clear();
    super.dispose();
  }

  Future<void> _activateEntry(int index) async {
    hover?.cancel();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (index < 0 || index >= _entries.length) return;
    final entry = _entries[index];
    if (!entry.enabled || open != null) return;
    if (entry.submenu.isEmpty) {
      MHaptics.selection(context);
      if (entry.closeOnSelect) {
        Navigator.of(context).pop(entry);
      } else {
        entry.onSelected?.call();
      }
      return;
    }
    final submenuKey = GlobalKey();
    final submenuEntries = widget.entriesBuilder != null
        ? _SubmenuEntries<T>(entry.submenu)
        : null;
    _submenuKey = submenuKey;
    _submenuEntries = submenuEntries;
    _openSubmenuValue = entry.value;
    _openSubmenuLabel = entry.label;
    nodes[index].requestFocus();
    setState(() => open = index);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_trackPointer);
    final result = await MMenu._show(
      context,
      .widget(nodes[index].context!),
      entry.submenu,
      widget.selected,
      widget.purpose,
      submenu: submenuKey,
      submenuEntries: submenuEntries,
      onBarrierTap: _barrierTap,
    );
    if (!mounted) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_trackPointer);
    hover?.cancel();
    pending = null;
    if (_submenuKey == submenuKey) {
      _submenuKey = null;
      _submenuEntries = null;
      _openSubmenuValue = null;
      _openSubmenuLabel = null;
      _pendingSubmenuUpdate = null;
      _closeSubmenuAfterFrame = false;
    }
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
      if (row < 0 ||
          row >= _entries.length ||
          row == open ||
          !_entries[row].enabled) {
        return;
      }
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
    final submenuKey = _submenuKey;
    final over = _covers(submenuKey?.currentContext, event.position)
        ? -1
        : _rowAt(event.position);
    final target =
        over < 0 ||
            over >= _entries.length ||
            over == open ||
            !_entries[over].enabled
        ? null
        : over;
    if (target == pending) return;
    hover?.cancel();
    pending = target;
    if (target == null) return;
    hover = Timer(const Duration(milliseconds: 150), () {
      pending = null;
      final panel = submenuKey?.currentContext;
      if (!mounted ||
          _submenuKey != submenuKey ||
          panel == null ||
          ModalRoute.of(panel)?.isCurrent != true) {
        return;
      }
      if (target < _entries.length && _entries[target].submenu.isNotEmpty) {
        next = target;
      }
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
        current < _entries.length &&
        _entries[current].submenu.isNotEmpty) {
      _activateEntry(current);
      return .handled;
    }
    final selectedIndex = _entries.indexWhere(_isEntrySelected);
    final initialWhenUnfocused =
        widget.purpose == _MenuPurpose.dropdown &&
            selectedIndex >= 0 &&
            _entries[selectedIndex].enabled
        ? selectedIndex
        : null;
    final next = _nextMenuNavigationIndex(
      _entries,
      key: key,
      current: current,
      initialWhenUnfocused: initialWhenUnfocused,
    );
    if (next != null) {
      nodes[next].requestFocus();
      return .handled;
    }
    final letter = event.character?.toLowerCase();
    if (nodes.isEmpty || letter == null || letter.trim().isEmpty) {
      return .ignored;
    }
    for (var step = 1; step <= nodes.length; step++) {
      final index = (current + step) % nodes.length;
      final entry = _entries[index];
      if (entry.enabled && entry.label.toLowerCase().startsWith(letter)) {
        showInputFocus(context);
        nodes[index].requestFocus();
        return .handled;
      }
    }
    return .ignored;
  }

  @override
  Widget build(BuildContext context) {
    _resolveEntries(context);
    final entries = _entries;
    final pointer = context.theme.density.mode == MuiDensityMode.pointer;
    final icons = entries.any((entry) => entry.icon != null);
    final showTrailingSlot = entries.any(
      (entry) =>
          entry is _Entry<T> &&
          (entry.selected != null || entry.value == widget.selected),
    );
    final hasEnabled = entries.any((entry) => entry.enabled);
    return Focus(
      focusNode: _menuFocus,
      canRequestFocus: byMouse || !hasEnabled,
      autofocus: byMouse,
      skipTraversal: true,
      onKeyEvent: key,
      child: MenuPanel(
        key: widget.submenu,
        title: widget.title,
        children: [
          for (final (index, entry) in entries.indexed)
            if (entry is MMenuDivider)
              Padding(
                padding: EdgeInsets.symmetric(
                  vertical: pointer ? 4 : 5,
                  horizontal: 8,
                ),
                child: const MDivider(),
              )
            else if (entry is MMenuHeader)
              MenuPanelHeader(
                label: entry.label,
                hasLeadingSlot: icons,
                afterDivider: index > 0 && entries[index - 1] is MMenuDivider,
              )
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
                  selected: _isEntrySelected(entry),
                  submenuOpen: index == open,
                  highlighted: open == null ? null : false,
                  showLeadingSlot: icons,
                  showSubmenu: entry.submenu.isNotEmpty,
                  showTrailingSlot: showTrailingSlot,
                  autofocus: !byMouse && index == _initialFocus,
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
