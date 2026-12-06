import 'package:mui/mui.dart';

const double _kHorizontalPadding = 16;

const double _kSlotGap = 16;

class MListHeader extends StatelessWidget {
  const MListHeader({
    super.key,
    this.title,
    this.titleWidget,
    this.subtitle,
    this.subtitleWidget,
  }) : assert(title != null || titleWidget != null);

  final String? title;
  final Widget? titleWidget;

  final String? subtitle;
  final Widget? subtitleWidget;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Padding(
      padding: const .fromLTRB(_kHorizontalPadding, 16, _kHorizontalPadding, 8),
      child: Column(
        crossAxisAlignment: .start,
        mainAxisSize: .min,
        children: [
          _asText(title, titleWidget, theme.typography.titleLarge.primary)!,
          if (subtitle != null || subtitleWidget != null)
            _asText(
              subtitle,
              subtitleWidget,
              theme.typography.bodyMedium.onSurfaceVariant,
            )!,
        ],
      ),
    );
  }
}

Widget? _asText(String? text, Widget? widget, TextStyle style) =>
    switch (widget) {
      Text(style: null) => DefaultTextStyle.merge(style: style, child: widget),
      null => text == null ? null : Text(text, style: style),
      _ => widget,
    };

class MListDivider extends StatelessWidget {
  const MListDivider({super.key});

  @override
  Widget build(BuildContext context) => const MDivider(
    space: 0,
    indent: _kHorizontalPadding,
    endIndent: _kHorizontalPadding,
  );
}

class MListTile extends StatelessWidget {
  static Widget radio<T>({
    Key? key,
    required T value,
    required String title,
    Widget? subtitleWidget,
    bool enabled = true,
  }) => _RadioTile<T>(
    key: key,
    value: value,
    title: title,
    subtitle: subtitleWidget,
    enabled: enabled,
  );

  const MListTile({
    super.key,
    String? title,
    this.titleWidget,
    this.hoverActions = const [],
    this.contextMenu = const [],
    this.subtitle,
    this.subtitleWidget,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.leading,
    this.isFirst,
    this.isLast,
    this.contentPadding,
    this.tileColor,
    this.shape,
    this.selected = false,
    this.canRequestFocus = true,
    this.semanticButton = true,
  }) : assert(title != null || titleWidget != null),
       title = title ?? '',
       value = null,
       busy = false,
       _switch = false,
       onChanged = null;

  const MListTile.switchTile({
    super.key,
    String? title,
    this.titleWidget,
    this.subtitle,
    this.subtitleWidget,
    this.leading,
    this.isFirst,
    this.isLast,
    required bool this.value,
    required this.onChanged,
    this.busy = false,
    this.selected = false,
    this.hoverActions = const [],
    this.contextMenu = const [],
  }) : assert(title != null || titleWidget != null),
       title = title ?? '',
       _switch = true,
       trailing = null,
       onTap = null,
       onLongPress = null,
       contentPadding = null,
       tileColor = null,
       shape = null,
       canRequestFocus = false,
       semanticButton = false;
  const MListTile.checkbox({
    super.key,
    String? title,
    this.titleWidget,
    this.subtitle,
    this.subtitleWidget,
    this.leading,
    this.isFirst,
    this.isLast,
    required bool this.value,
    required this.onChanged,
    this.selected = false,
    this.hoverActions = const [],
    this.contextMenu = const [],
  }) : assert(title != null || titleWidget != null),
       title = title ?? '',
       _switch = false,
       busy = false,
       trailing = null,
       onTap = null,
       onLongPress = null,
       contentPadding = null,
       tileColor = null,
       shape = null,
       canRequestFocus = true,
       semanticButton = false;
  final String title;
  final Widget? titleWidget;
  final List<Widget> hoverActions;
  final List<MMenuEntry<Object?>> contextMenu;
  final bool? value;
  final bool _switch;
  final bool busy;
  final ValueChanged<bool>? onChanged;

  final String? subtitle;
  final Widget? subtitleWidget;

  final Widget? trailing;

  final Widget? leading;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  final bool? isFirst;

  final bool? isLast;

  final EdgeInsets? contentPadding;

  final Color? tileColor;

  final ShapeBorder? shape;

  final bool selected;

  final bool canRequestFocus;
  final bool semanticButton;

  @override
  Widget build(BuildContext context) =>
      _switch ? _SwitchTile(this) : _build(context);

  Widget _build(BuildContext context, [GlobalKey<MSwitchState>? switchKey]) {
    if (hoverActions.isNotEmpty &&
        context.theme.density.mode == MuiInputMode.pointer) {
      return _HoverActions(
        focusable: canRequestFocus && onTap == null && value == null,
        child: Builder(builder: (context) => _buildRow(context, switchKey)),
      );
    }
    return _buildRow(context, switchKey);
  }

  Widget _buildRow(
    BuildContext context,
    GlobalKey<MSwitchState>? switchKey, {
    bool visualOnly = false,
  }) {
    final theme = context.theme;
    final density = theme.density;
    final pointer = density.mode == MuiInputMode.pointer;
    final rowValue = value;
    final callback = onChanged;
    final accessory = rowValue == null
        ? trailing
        : _switch
        ? MSwitch(
            key: switchKey,
            value: rowValue,
            onChanged: callback,
            busy: busy,
          )
        : ExcludeSemantics(
            child: SizedBox.square(
              dimension: 22,
              child: MSelectMark(selected: rowValue, enabled: callback != null),
            ),
          );
    final tap = rowValue == null
        ? onTap
        : callback == null || busy
        ? null
        : switchKey != null
        ? () => switchKey.currentState?.requestToggle()
        : () => callback(!rowValue);
    void menu(Offset position) =>
        MMenu.showAt(context, position, entries: contextMenu);

    final fg = selected ? theme.colors.onSecondaryContainer : null;
    final titleStyle = selected
        ? theme.typography.bodyLarge.emphasized.onSecondaryContainer
        : theme.typography.bodyLarge.onSurface;
    final subtitleStyle = selected
        ? theme.typography.bodyMedium.onSecondaryContainer
        : theme.typography.bodyMedium.onSurfaceVariant;

    final heading = _asText(title, titleWidget, titleStyle)!;
    final detail = _asText(subtitle, subtitleWidget, subtitleStyle);

    Widget row = Padding(
      padding:
          contentPadding ??
          EdgeInsets.symmetric(
            horizontal: pointer ? 12 : _kHorizontalPadding,
            vertical: pointer ? 4 : 8,
          ),
      child: Row(
        children: [
          if (leading != null) ...[
            IconTheme.merge(
              data: IconThemeData(
                color: fg ?? theme.colors.onSurfaceVariant,
                size: density.iconLg,
              ),
              child: leading!,
            ),
            const SizedBox(width: _kSlotGap),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              mainAxisSize: .min,
              children: [heading, ?detail],
            ),
          ),
          if (accessory != null) ...[
            const SizedBox(width: _kSlotGap),
            IconTheme.merge(
              data: IconThemeData(
                color: fg ?? theme.colors.onSurfaceVariant,
                size: density.iconLg,
              ),
              child: accessory,
            ),
          ],
          if (!busy &&
              pointer &&
              hoverActions.isNotEmpty &&
              _HoverValue.of(context))
            ...hoverActions,
        ],
      ),
    );

    row = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: detail == null
            ? density.rowOneLineMin
            : density.rowTwoLineMin,
      ),
      child: Align(alignment: .centerLeft, child: row),
    );

    final background = selected ? theme.colors.secondaryContainer : tileColor;
    if (background != null) row = ColoredBox(color: background, child: row);

    final radius = pointer
        ? MuiRadius.inside(
            BorderRadius.circular(theme.containerRadius(.group)),
            4,
          )
        : _groupRadius(context);

    if (!visualOnly) {
      row = MInkWell(
        semanticButton: semanticButton,
        enabled: !busy,
        focusIndicator: .highlight,
        onSecondaryTapAt: contextMenu.isEmpty ? null : menu,
        onLongPressStart: contextMenu.isEmpty
            ? null
            : (details) => menu(details.globalPosition),
        onTap: tap,
        onLongPress: onLongPress,
        canRequestFocus: canRequestFocus,
        borderRadius: shape == null ? radius : null,
        shape: shape,
        child: row,
      );
    }
    if (_switch) {
      row = MergeSemantics(child: row);
    } else if (rowValue != null) {
      row = MergeSemantics(
        child: Semantics(
          checked: rowValue,
          enabled: callback != null,
          child: row,
        ),
      );
    }
    if (selected) row = Semantics(selected: true, child: row);
    return pointer
        ? Padding(padding: const EdgeInsets.all(4), child: row)
        : row;
  }

  static Widget groupItem({
    required int index,
    required int count,
    required Widget child,
  }) {
    final first = index == 0;
    final last = index == count - 1;
    if (!first && !last) return child;
    return Builder(
      builder: (context) {
        final radius = Radius.circular(context.theme.containerRadius(.group));
        return ClipRRect(
          borderRadius: BorderRadius.vertical(
            top: first ? radius : Radius.zero,
            bottom: last ? radius : Radius.zero,
          ),
          child: child,
        );
      },
    );
  }

  BorderRadius? _groupRadius(BuildContext context) {
    if (isFirst != true && isLast != true) return null;
    final r = Radius.circular(context.theme.containerRadius(.group));
    return .vertical(
      top: isFirst == true ? r : Radius.zero,
      bottom: isLast == true ? r : Radius.zero,
    );
  }
}

class _RadioTile<T> extends StatefulWidget {
  const _RadioTile({
    super.key,
    required this.value,
    required this.title,
    this.subtitle,
    required this.enabled,
  });
  final T value;
  final String title;
  final Widget? subtitle;
  final bool enabled;

  @override
  State<_RadioTile<T>> createState() => _RadioTileState<T>();
}

class _RadioTileState<T> extends State<_RadioTile<T>> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final registry = RadioGroup.maybeOf<T>(context);
    return MergeSemantics(
      child: RawRadio<T>(
        value: widget.value,
        focusNode: _focus,
        autofocus: false,
        toggleable: false,
        enabled: widget.enabled,
        groupRegistry: registry,
        mouseCursor: WidgetStatePropertyAll(
          widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        ),
        builder: (context, state) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: MuiRadius.sm,
            border: state.states.contains(WidgetState.focused)
                ? Border.all(
                    color: theme.colors.primary,
                    width: theme.borders.focusRing,
                  )
                : null,
            color: state.states.contains(WidgetState.hovered)
                ? theme.colors.onSurface.withValues(
                    alpha: theme.states.hoverOpacity,
                  )
                : MColors.transparent,
          ),
          child: Opacity(
            opacity: widget.enabled ? 1 : theme.states.disabledOpacity,
            child: MListTile(
              title: widget.title,
              subtitleWidget: widget.subtitle,
              leading: SizedBox.square(
                dimension: 22,
                child: MSelectMark(selected: state.value == true),
              ),
            )._buildRow(context, null, visualOnly: true),
          ),
        ),
      ),
    );
  }
}

class _SwitchTile extends StatefulWidget {
  const _SwitchTile(this.tile);
  final MListTile tile;

  @override
  State<_SwitchTile> createState() => _SwitchTileState();
}

class _SwitchTileState extends State<_SwitchTile> {
  final _switchKey = GlobalKey<MSwitchState>();

  @override
  Widget build(BuildContext context) => widget.tile._build(context, _switchKey);
}

class _HoverValue extends InheritedWidget {
  const _HoverValue({required this.visible, required super.child});
  final bool visible;
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HoverValue>()?.visible ??
      false;
  @override
  bool updateShouldNotify(_HoverValue old) => visible != old.visible;
}

class _HoverActions extends StatefulWidget {
  const _HoverActions({required this.child, required this.focusable});
  final bool focusable;
  final Widget child;
  @override
  State<_HoverActions> createState() => _HoverActionsState();
}

class _HoverActionsState extends State<_HoverActions> {
  bool hovered = false, focused = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => hovered = true),
    onExit: (_) => setState(() => hovered = false),
    child: Focus(
      canRequestFocus: widget.focusable,
      onFocusChange: (value) => setState(() => focused = value),
      child: _HoverValue(
        visible:
            hovered ||
            (focused &&
                (MInputScope.maybeOf(context)?.focusVisible ??
                    FocusManager.instance.highlightMode ==
                        FocusHighlightMode.traditional)),
        child: widget.child,
      ),
    ),
  );
}
