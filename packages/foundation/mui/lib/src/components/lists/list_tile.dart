import 'package:mui/mui.dart';
import 'package:mui/src/components/controls/select.dart' show openSelectMenu;
import 'package:mui/src/components/controls/switch.dart' show MSwitchState;
import 'package:mui/src/components/lists/list_subgroup.dart'
    show ListSubgroupScope;
import 'package:mui/src/components/lists/sliver_setting_group.dart'
    show SettingGroupScope;

const double _kHorizontalPadding = 16;

const double _kSlotGap = 16;

class MListHeader extends StatelessWidget {
  const MListHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.first = false,
  });

  final String title;

  final String? subtitle;
  final Widget? trailing;

  /// The page supplies the top spacing for its first pointer group.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final inPointerSettingGroup =
        theme.density.mode == MuiDensityMode.pointer &&
        SettingGroupScope.of(context);
    final titleRole = theme.density.mode == .pointer
        ? theme.typography.titleMedium
        : theme.typography.titleLarge;
    final heading = Text(
      title,
      style: inPointerSettingGroup ? titleRole.emphasized.text : titleRole.text,
    );
    return Padding(
      padding: inPointerSettingGroup
          ? EdgeInsets.fromLTRB(8, first ? 0 : 32, 8, 6)
          : const EdgeInsets.fromLTRB(
              _kHorizontalPadding,
              16,
              _kHorizontalPadding,
              8,
            ),
      child: Column(
        crossAxisAlignment: .start,
        mainAxisSize: .min,
        children: [
          if (trailing case final action?)
            Row(
              spacing: 8,
              children: [
                Expanded(child: heading),
                action,
              ],
            )
          else
            heading,
          if (subtitle case final detail?)
            Text(detail, style: theme.typography.bodyMedium.textMuted),
        ],
      ),
    );
  }
}

Widget? _asText(String? text, Widget? widget, TextStyle style) =>
    switch (widget) {
      null => text == null ? null : Text(text, style: style),
      _ => DefaultTextStyle.merge(style: style, child: widget),
    };

/// A zero-space hairline between adjacent rows.
class MListDivider extends StatelessWidget {
  const MListDivider({super.key, this.indent, this.endIndent});

  final double? indent;
  final double? endIndent;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final pointer = theme.density.mode == .pointer;
    final inset = pointer ? 8.0 : _kHorizontalPadding;
    final colors = theme.colors;
    return MDivider(
      space: 0,
      indent:
          indent ??
          (pointer
              ? SettingGroupScope.maybeOf(context)?.dividerIndent
              : null) ??
          inset,
      endIndent: endIndent ?? inset,
      color: pointer ? Color.alphaBlend(colors.fill, colors.background) : null,
    );
  }
}

class MListTile extends StatelessWidget {
  /// Start of the text column in pointer groups with standard leading icons.
  static double leadingTextInsetOf(BuildContext context) =>
      8 + context.theme.density.iconLg + _kSlotGap;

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

  /// Desktop shows an [MSelect] trigger; on mobile the whole row opens the
  /// menu.
  static Widget select<T>({
    Key? key,
    required String title,
    String? subtitle,
    Widget? leading,
    Widget? secondaryTrailing,
    required T? value,
    required List<MSelectOption<T>> options,
    required ValueChanged<T>? onChanged,
    String? placeholder,
    bool? isFirst,
    bool? isLast,
  }) => _SelectTile<T>(
    key: key,
    title: title,
    subtitle: subtitle,
    leading: leading,
    secondaryTrailing: secondaryTrailing,
    value: value,
    options: options,
    onChanged: onChanged,
    placeholder: placeholder,
    isFirst: isFirst,
    isLast: isLast,
  );

  const MListTile({
    super.key,
    String? title,
    this.titleWidget,
    this.hoverActions = const [],
    this.replaceSecondaryOnHover = false,
    this.contextMenu = const [],
    this.subtitle,
    this.subtitleWidget,
    this.trailing,
    this.secondaryTrailing,
    this.onTap,
    this.onLongPress,
    this.leading,
    this.isFirst,
    this.isLast,
    this.contentPadding,
    this.selected = false,
    this.focusNode,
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
    this.secondaryTrailing,
    this.isFirst,
    this.isLast,
    required bool this.value,
    required this.onChanged,
    this.busy = false,
    this.selected = false,
  }) : hoverActions = const [],
       replaceSecondaryOnHover = false,
       contextMenu = const [],
       assert(title != null || titleWidget != null),
       title = title ?? '',
       _switch = true,
       trailing = null,
       onTap = null,
       onLongPress = null,
       contentPadding = null,
       focusNode = null,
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
  }) : hoverActions = const [],
       replaceSecondaryOnHover = false,
       contextMenu = const [],
       assert(title != null || titleWidget != null),
       title = title ?? '',
       _switch = false,
       busy = false,
       secondaryTrailing = null,
       trailing = null,
       onTap = null,
       onLongPress = null,
       contentPadding = null,
       focusNode = null,
       canRequestFocus = true,
       semanticButton = false;
  final String title;
  final Widget? titleWidget;

  /// Revealed on hover or focus. Touch has no hover, so each must also be in
  /// [contextMenu].
  final List<Widget> hoverActions;

  /// Swap the secondary value for actions while keeping [trailing] in place.
  final bool replaceSecondaryOnHover;
  final List<MMenuEntry<Object?>> contextMenu;
  final bool? value;
  final bool _switch;
  final bool busy;
  final ValueChanged<bool>? onChanged;

  final String? subtitle;
  final Widget? subtitleWidget;

  final Widget? trailing;

  /// A second control or value immediately before the trailing accessory.
  final Widget? secondaryTrailing;

  final Widget? leading;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  final bool? isFirst;

  final bool? isLast;

  final EdgeInsets? contentPadding;

  final bool selected;

  final FocusNode? focusNode;

  final bool canRequestFocus;
  final bool semanticButton;

  @override
  Widget build(BuildContext context) =>
      _switch ? _SwitchTile(this) : _build(context);

  Widget _build(BuildContext context, [GlobalKey<MSwitchState>? switchKey]) {
    assert(
      hoverActions.isEmpty || contextMenu.isNotEmpty,
      'hoverActions show only under a mouse; repeat them in contextMenu '
      'so a touch screen reaches them by long press.',
    );
    if (hoverActions.isNotEmpty &&
        context.theme.density.mode == MuiDensityMode.pointer) {
      return _HoverActions(
        focusable: canRequestFocus && onTap == null && value == null,
        builder: (context, visible) => _buildRow(context, switchKey, visible),
      );
    }
    return _buildRow(context, switchKey);
  }

  Widget _buildRow(
    BuildContext context,
    GlobalKey<MSwitchState>? switchKey, [
    ValueNotifier<bool>? actionsVisible,
  ]) {
    final theme = context.theme;
    final density = theme.density;
    final pointer = density.mode == MuiDensityMode.pointer;
    final settingGroup = SettingGroupScope.maybeOf(context);
    final subgroup = ListSubgroupScope.of(context);
    final inPointerSettingGroup = pointer && settingGroup != null;
    final effectiveLeading =
        subgroup ||
            (inPointerSettingGroup &&
                settingGroup.hideLeadingIcons &&
                leading is Icon)
        ? null
        : leading;
    final rowValue = value;
    final callback = onChanged;
    final accessory = rowValue == null
        ? trailing
        : _switch
        ? MSwitch(
            key: switchKey,
            semanticLabel: secondaryTrailing == null ? null : title,
            value: rowValue,
            onChanged: callback,
            busy: busy,
          )
        : MSelectMark(selected: rowValue, enabled: callback != null);
    final tap = rowValue == null
        ? onTap
        : callback == null || busy
        ? null
        : switchKey != null
        ? () => switchKey.currentState?.requestToggle()
        : () => callback(!rowValue);
    void menu(Offset position) =>
        MMenu.showAt(context, position, entries: contextMenu);

    final colors = theme.colors;
    final fg = selected ? colors.onAccentSoft : null;
    final background = selected ? colors.accentSoft : null;
    final titleRole = inPointerSettingGroup
        ? theme.typography.bodyMedium
        : theme.typography.bodyLarge;
    final titleStyle = (selected ? titleRole.emphasized : titleRole).withColor(
      fg ?? colors.text,
    );
    final subtitleRole = inPointerSettingGroup
        ? theme.typography.bodySmall
        : theme.typography.bodyMedium;
    final subtitleStyle = subtitleRole.withColor(fg ?? colors.textMuted);

    var heading = _asText(title, titleWidget, titleStyle)!;
    var detail = _asText(subtitle, subtitleWidget, subtitleStyle);

    if (subgroup) {
      const size = 9.0;
      final indent = pointer ? 22.0 : density.iconLg + _kSlotGap;
      final start = pointer ? 4.0 : (density.iconLg - size) / 2;
      heading = Row(
        children: [
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: start,
              end: indent - start - size,
            ),
            child: CustomPaint(
              size: const Size.square(size),
              painter: _CornerPainter(
                colors.borderHover,
                Directionality.of(context),
              ),
            ),
          ),
          Expanded(child: heading),
        ],
      );
      if (detail != null) {
        detail = Padding(
          padding: EdgeInsetsDirectional.only(start: indent),
          child: detail,
        );
      }
    }

    Widget row = Padding(
      padding:
          contentPadding ??
          (inPointerSettingGroup
              ? EdgeInsets.symmetric(horizontal: 8, vertical: subgroup ? 6 : 12)
              : EdgeInsets.symmetric(
                  horizontal: pointer ? 12 : _kHorizontalPadding,
                  vertical: pointer ? 4 : 8,
                )),
      child: Row(
        children: [
          if (effectiveLeading != null) ...[
            IconTheme.merge(
              data: IconThemeData(
                color: fg ?? theme.colors.textMuted,
                size: density.iconLg,
              ),
              child: effectiveLeading,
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
          if (!busy && actionsVisible != null)
            ValueListenableBuilder(
              valueListenable: actionsVisible,
              builder: (_, visible, _) => visible
                  ? Row(mainAxisSize: .min, children: hoverActions)
                  : replaceSecondaryOnHover && secondaryTrailing != null
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: _kSlotGap,
                      ),
                      child: secondaryTrailing,
                    )
                  : const SizedBox.shrink(),
            ),
          if (secondaryTrailing case final secondary?
              when !replaceSecondaryOnHover ||
                  actionsVisible == null ||
                  busy) ...[
            const SizedBox(width: _kSlotGap),
            secondary,
          ],
          if (accessory != null) ...[
            SizedBox(width: secondaryTrailing == null ? _kSlotGap : 8),
            IconTheme.merge(
              data: IconThemeData(
                color: fg ?? theme.colors.textMuted,
                size: density.iconLg,
              ),
              child: accessory,
            ),
          ],
        ],
      ),
    );

    row = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: inPointerSettingGroup
            ? (detail == null ? 56.0 : 64.0) - (subgroup ? 8 : 0)
            : detail == null
            ? density.rowOneLineMin
            : density.rowTwoLineMin,
      ),
      child: Align(alignment: .centerLeft, child: row),
    );

    if (fg != null) {
      row = DefaultTextStyle.merge(
        style: DefaultTextStyle.of(context).style.copyWith(color: fg),
        child: row,
      );
    }

    final radius = inPointerSettingGroup
        ? theme.containerBorderRadius(.group)
        : pointer
        ? MuiRadius.inside(
            BorderRadius.circular(theme.containerRadius(.group)),
            4,
          )
        : _groupRadius(context);
    final quietRow = inPointerSettingGroup && _switch;

    if (tap != null || onLongPress != null || contextMenu.isNotEmpty) {
      row = MInkWell(
        backgroundColor: background,
        hoverColor: selected
            ? colors.accentSoftHover
            : quietRow
            ? MColors.transparent
            : colors.fill,
        pressedColor: selected
            ? colors.accentSoftPressed
            : quietRow
            ? MColors.transparent
            : colors.fillHover,
        semanticButton: semanticButton,
        enabled: !busy,
        focusIndicator: .inset,
        onSecondaryTapAt: contextMenu.isEmpty ? null : menu,
        onLongPressStart: contextMenu.isEmpty
            ? null
            : (details) => menu(details.globalPosition),
        onTap: tap,
        onLongPress: onLongPress,
        focusNode: focusNode,
        canRequestFocus: canRequestFocus,
        borderRadius: radius,
        child: row,
      );
    } else {
      if (background != null) row = ColoredBox(color: background, child: row);
      if (radius != null) row = MClip(borderRadius: radius, child: row);
    }
    if (_switch) {
      if (secondaryTrailing == null) row = MergeSemantics(child: row);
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
    return pointer && !inPointerSettingGroup
        ? Padding(padding: const EdgeInsets.all(4), child: row)
        : row;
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

class _CornerPainter extends CustomPainter {
  const _CornerPainter(this.color, this.direction);

  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == .rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawPath(
      Path()
        ..moveTo(1, 0.8)
        ..lineTo(1, 4.5)
        ..arcToPoint(
          const Offset(4.2, 7.7),
          radius: const Radius.circular(3.2),
          clockwise: false,
        )
        ..lineTo(8.2, 7.7),
      Paint()
        ..color = color
        ..style = .stroke
        ..strokeWidth = 1.4
        ..strokeCap = .round,
    );
  }

  @override
  bool shouldRepaint(_CornerPainter oldDelegate) =>
      color != oldDelegate.color || direction != oldDelegate.direction;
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

class _RadioTileState<T> extends State<_RadioTile<T>> with RadioClient<T> {
  @override
  final focusNode = FocusNode();
  @override
  bool get enabled => widget.enabled;
  @override
  bool get tristate => false;
  @override
  T get radioValue => widget.value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    registry = RadioGroup.maybeOf<T>(context);
  }

  @override
  void dispose() {
    registry = null;
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final group = registry!;
    final checked = group.groupValue == radioValue;
    final apple = context.theme.platform.isApple;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        enabled: enabled,
        checked: checked,
        selected: apple ? checked : null,
        hint: apple && !checked
            ? WidgetsLocalizations.of(context).radioButtonUnselectedLabel
            : null,
        child: Opacity(
          opacity: enabled ? 1 : context.theme.states.disabledOpacity,
          child: MListTile(
            title: widget.title,
            subtitleWidget: widget.subtitle,
            semanticButton: false,
            focusNode: focusNode,
            trailing: MSelectMark(selected: checked),
            onTap: enabled
                ? () {
                    if (!checked) group.onChanged(radioValue);
                  }
                : null,
          ),
        ),
      ),
    );
  }
}

class _SelectTile<T> extends StatefulWidget {
  const _SelectTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.secondaryTrailing,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder,
    this.isFirst,
    this.isLast,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? secondaryTrailing;
  final T? value;
  final List<MSelectOption<T>> options;
  final ValueChanged<T>? onChanged;
  final String? placeholder;
  final bool? isFirst;
  final bool? isLast;

  @override
  State<_SelectTile<T>> createState() => _SelectTileState<T>();
}

class _SelectTileState<T> extends State<_SelectTile<T>> {
  final _anchorKey = GlobalKey();
  bool _open = false;

  bool get _enabled =>
      widget.onChanged != null && widget.options.any((o) => o.enabled);

  String get _displayLabel {
    for (final option in widget.options) {
      if (option.value == widget.value) return option.label;
    }
    return widget.placeholder ?? '';
  }

  Future<void> _openTouchMenu() async {
    if (!_enabled || _open) return;
    final anchorContext = _anchorKey.currentContext ?? context;
    _open = true;
    MSelectOption<T>? picked;
    try {
      picked = await openSelectMenu<T>(
        anchorContext: anchorContext,
        value: widget.value,
        options: widget.options,
      );
    } finally {
      _open = false;
    }
    if (!mounted || picked == null) return;
    final stillAllowed = widget.options.any(
      (option) => option.enabled && option.value == picked!.value,
    );
    if (stillAllowed && picked.value != widget.value) {
      widget.onChanged?.call(picked.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final pointer = theme.density.mode == MuiDensityMode.pointer;
    if (pointer) {
      return MListTile(
        title: widget.title,
        subtitle: widget.subtitle,
        leading: widget.leading,
        secondaryTrailing: widget.secondaryTrailing,
        isFirst: widget.isFirst,
        isLast: widget.isLast,
        canRequestFocus: false,
        semanticButton: false,
        trailing: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: MSelect<T>(
            value: widget.value,
            options: widget.options,
            onChanged: widget.onChanged,
            placeholder: widget.placeholder,
            semanticLabel: widget.title,
          ),
        ),
      );
    }

    final enabled = _enabled;
    final colors = theme.colors;
    final label = _displayLabel;
    final color = enabled ? colors.textMuted : theme.disabledForeground;
    return Semantics(
      value: label,
      child: MListTile(
        title: widget.title,
        subtitle: widget.subtitle,
        leading: widget.leading,
        secondaryTrailing: widget.secondaryTrailing,
        isFirst: widget.isFirst,
        isLast: widget.isLast,
        onTap: enabled ? _openTouchMenu : null,
        trailing: KeyedSubtree(
          key: _anchorKey,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Row(
              mainAxisSize: .min,
              children: [
                Flexible(
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: theme.typography.bodyMedium.withColor(color),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(LucideIcons.chevronsUpDown, size: 15, color: color),
              ],
            ),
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

class _HoverActions extends StatefulWidget {
  const _HoverActions({required this.builder, required this.focusable});
  final bool focusable;
  final Widget Function(BuildContext, ValueNotifier<bool>) builder;

  @override
  State<_HoverActions> createState() => _HoverActionsState();
}

class _HoverActionsState extends State<_HoverActions> {
  final _visible = ValueNotifier(false);
  bool _hovered = false, _focused = false, _focusVisible = false;

  void _update() => _visible.value = _hovered || (_focused && _focusVisible);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _focusVisible = MInputScope.focusVisibleOf(context);
    _update();
  }

  @override
  void dispose() {
    _visible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) {
      _hovered = true;
      _update();
    },
    onExit: (_) {
      _hovered = false;
      _update();
    },
    child: Focus(
      canRequestFocus: widget.focusable,
      onFocusChange: (value) {
        _focused = value;
        _update();
      },
      child: widget.builder(context, _visible),
    ),
  );
}
