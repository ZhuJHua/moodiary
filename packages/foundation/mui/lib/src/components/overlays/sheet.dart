import 'package:flutter/gestures.dart' show Drag, Velocity, VelocityTracker;
import 'package:mui/mui.dart';
import 'package:mui/src/components/overlays/action_bar.dart' show MActionBar;
import 'package:mui/src/components/overlays/dialog_presentation.dart';
import 'package:mui/src/components/primitives/icon_disc.dart';
import 'package:mui/src/components/primitives/option_highlight.dart';
import 'package:mui/src/foundation/back_gesture.dart';

part 'sheet_routes.dart';
part 'sheet_scroll.dart';

const double _kSheetDefaultWidth = 560;
const double _kSheetOptionsWidth = 400;
const double _kSheetActionHeight = 52;
const double _kSheetActionGap = 12;
const double _kSheetPadding = 20;
const double _kPanelTopPadding = 16;

abstract final class MSheet {
  /// Shows a modal sheet (bottom sheet in touch density, centered dialog in
  /// pointer density).
  ///
  /// Desktop dialog top spacing is supplied by [MSheetScaffold]; custom
  /// non-scaffold builders own their own top padding.
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool showHandle = true,
    double width = _kSheetDefaultWidth,
    AnimationStyle? animationStyle,
    bool barrierDismissible = true,
    bool enableDrag = true,
  }) {
    final pointer = context.theme.density.mode == MuiDensityMode.pointer;
    final style = MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : animationStyle;
    final navigator = Navigator.of(context, rootNavigator: true);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final labels = MuiLocalizations.of(context, allowFallback: true);
    final scrim = context.theme.colors.scrim.withValues(
      alpha: context.theme.states.barrierOpacity,
    );
    if (pointer) {
      return navigator.push(
        _CenteredSheetRoute<T>(
          themes: themes,
          labels: labels,
          barrierColor: scrim,
          barrierDismissible: barrierDismissible,
          style: style,
          builder: builder,
          width: width,
        ),
      );
    }
    return navigator.push(
      _BottomSheetRoute<T>(
        themes: themes,
        labels: labels,
        barrierColor: scrim,
        barrierDismissible: barrierDismissible,
        style: style,
        builder: builder,
        showHandle: showHandle,
        enableDrag: enableDrag,
      ),
    );
  }

  static Future<T?> notice<T>(
    BuildContext context, {
    required String title,
    String? subtitle,
    IconData? icon,
    Widget? hero,
    required List<MNoticeItem> items,
    Widget? footer,
    required List<MAction<T>> actions,
  }) {
    return MSheet.show<T>(
      context,
      builder: (sheetContext) {
        final heroRadius = sheetContext.theme.containerBorderRadius(.group);
        return MSheetScaffold<T>(
          title: title,
          subtitle: subtitle,
          icon: icon,
          actions: actions,
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 16,
            children: [
              if (hero != null)
                DecoratedBox(
                  decoration: MuiShape.decoration(
                    color: sheetContext.theme.colors.fill,
                    borderRadius: heroRadius,
                  ),
                  child: MClip(
                    borderRadius: heroRadius,
                    child: MuiRadiusScope(
                      radius: heroRadius,
                      child: Padding(
                        padding: const .symmetric(horizontal: 14, vertical: 12),
                        child: hero,
                      ),
                    ),
                  ),
                ),
              ...items,
              ?footer,
            ],
          ),
        );
      },
    );
  }

  /// A choice list: every row carries a select mark and [selected] is marked.
  static Future<T?> picker<T>(
    BuildContext context, {
    required String title,
    String? subtitle,
    IconData? icon,
    required List<MSheetOption<T>> options,
    T? selected,
    String? cancelLabel,
    Widget? footer,
  }) => _options<T>(
    context,
    title: title,
    subtitle: subtitle,
    icon: icon,
    options: options,
    selectedOf: (option) => option.value == selected,
    cancelLabel: cancelLabel,
    footer: footer,
  );

  /// An action list (share as, open with): plain rows, no select marks.
  static Future<T?> actions<T>(
    BuildContext context, {
    required String title,
    String? subtitle,
    IconData? icon,
    required List<MSheetOption<T>> options,
    String? cancelLabel,
    Widget? footer,
  }) => _options<T>(
    context,
    title: title,
    subtitle: subtitle,
    icon: icon,
    options: options,
    selectedOf: (_) => null,
    cancelLabel: cancelLabel,
    footer: footer,
  );

  static Future<T?> _options<T>(
    BuildContext context, {
    required String title,
    required String? subtitle,
    required IconData? icon,
    required List<MSheetOption<T>> options,
    required bool? Function(MSheetOption<T>) selectedOf,
    required String? cancelLabel,
    required Widget? footer,
  }) {
    return MSheet.show<T>(
      context,
      width: _kSheetOptionsWidth,
      builder: (sheetContext) => MSheetScaffold<T>(
        title: title,
        subtitle: subtitle,
        icon: icon,
        actions: [
          MAction(
            label: cancelLabel ?? sheetContext.muiL10n.cancel,
            role: .cancel,
          ),
        ],
        child: Column(
          crossAxisAlignment: .stretch,
          mainAxisSize: .min,
          children: [
            MListGroup(
              children: [
                for (final option in options)
                  MSheetOptionTile<T>(
                    option: option,
                    selected: selectedOf(option),
                    onTap: () => Navigator.of(sheetContext).pop(option.value),
                  ),
              ],
            ),
            ?footer,
          ],
        ),
      ),
    );
  }
}

class MSheetOption<T> {
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final bool enabled;

  const MSheetOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.leading,
    this.enabled = true,
  });
}

class MSheetOptionTile<T> extends StatefulWidget {
  final MSheetOption<T> option;

  /// Whether this choice is the current one; null makes a plain action row
  /// with no select mark.
  final bool? selected;
  final VoidCallback? onTap;

  const MSheetOptionTile({
    super.key,
    required this.option,
    this.selected,
    this.onTap,
  });

  @override
  State<MSheetOptionTile<T>> createState() => _MSheetOptionTileState<T>();
}

class _MSheetOptionTileState<T> extends State<MSheetOptionTile<T>> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final option = widget.option;
    final enabled = option.enabled && widget.onTap != null;
    final leading =
        option.leading ??
        (option.icon == null ? null : Icon(option.icon, size: 20));
    final selected = widget.selected;
    final choice = selected != null;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        checked: selected,
        inMutuallyExclusiveGroup: choice ? true : null,
        enabled: enabled,
        child: Opacity(
          opacity: enabled ? 1 : theme.states.disabledOpacity,
          child: OptionHighlight(
            enabled: enabled,
            focusNode: _focus,
            child: MListTile(
              focusNode: _focus,
              semanticButton: !choice,
              leading: leading,
              title: option.label,
              subtitle: option.subtitle,
              onTap: enabled ? widget.onTap : null,
              trailing: choice ? OptionMark(selected: selected) : null,
            ),
          ),
        ),
      ),
    );
  }
}

class MSheetScaffold<T> extends StatelessWidget {
  final String? title;

  final String? subtitle;
  final IconData? icon;
  final bool isDestructive;
  final Widget? child;
  final List<Widget>? slivers;
  final List<MAction<T>> actions;
  final MActionsLayout actionsLayout;

  const MSheetScaffold({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    this.isDestructive = false,
    this.child,
    this.slivers,
    this.actions = const [],
    this.actionsLayout = .auto,
  }) : assert((child == null) != (slivers == null));

  static const double _kFoldHeaderBelow = 240;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => _build(
        context,
        foldHeader:
            constraints.hasBoundedHeight &&
            constraints.maxHeight < _kFoldHeaderBelow,
      ),
    );
  }

  Widget _build(BuildContext context, {required bool foldHeader}) {
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final hasHeader = title != null || subtitle != null || icon != null;
    final pointer = context.theme.density.mode == MuiDensityMode.pointer;

    final header = hasHeader
        ? Padding(
            padding: foldHeader
                ? EdgeInsets.zero
                : EdgeInsets.fromLTRB(
                    _kSheetPadding,
                    pointer ? _kPanelTopPadding : 0,
                    _kSheetPadding,
                    0,
                  ),
            child: Row(
              children: [
                if (icon != null) ...[
                  // Pointer dialogs match MAlert's plain header icon.
                  if (pointer)
                    Icon(
                      icon,
                      size: 32,
                      color: isDestructive
                          ? scheme.danger.text
                          : scheme.textMuted,
                    )
                  else
                    IconDisc(
                      icon: icon!,
                      size: 40,
                      iconSize: 20,
                      isDestructive: isDestructive,
                    ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    mainAxisSize: .min,
                    children: [
                      if (title != null)
                        Text(
                          title!,
                          maxLines: 2,
                          overflow: .ellipsis,
                          style: typography.titleLarge.emphasized.text,
                        ),
                      if (subtitle != null)
                        Text(subtitle!, style: typography.bodySmall.textMuted),
                    ],
                  ),
                ),
              ],
            ),
          )
        : null;

    final padding = EdgeInsets.fromLTRB(
      _kSheetPadding,
      hasHeader && !foldHeader
          ? 16
          : pointer
          ? _kPanelTopPadding
          : 8,
      _kSheetPadding,
      actions.isEmpty ? 20 : 4,
    );
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (!foldHeader) ?header,
        Flexible(
          child: slivers != null
              ? CustomScrollView(
                  primary: false,
                  shrinkWrap: true,
                  slivers: [
                    SliverPadding(
                      padding: padding,
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          if (foldHeader && header != null)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: header,
                              ),
                            ),
                          ...slivers!,
                        ],
                      ),
                    ),
                  ],
                )
              : SingleChildScrollView(
                  padding: padding,
                  child: foldHeader && header != null
                      ? Column(
                          mainAxisSize: .min,
                          crossAxisAlignment: .stretch,
                          children: [
                            header,
                            const SizedBox(height: 16),
                            child!,
                          ],
                        )
                      : child,
                ),
        ),
        if (actions.isNotEmpty)
          Padding(
            padding: const .fromLTRB(_kSheetPadding, 16, _kSheetPadding, 16),
            child: MActionBar<T>(
              actions: actions,
              layout: actionsLayout,
              trailing: pointer,
              height: pointer
                  ? context.theme.density.controlMd
                  : _kSheetActionHeight,
              gap: _kSheetActionGap,
            ),
          ),
      ],
    );
  }
}
