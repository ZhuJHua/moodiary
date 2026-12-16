import 'package:flutter/gestures.dart' show Drag, Velocity, VelocityTracker;
import 'package:mui/mui.dart';
import 'package:mui/src/components/overlays/action_bar.dart' show MActionBar;
import 'package:mui/src/components/overlays/dialog_presentation.dart';
import 'package:mui/src/components/primitives/icon_disc.dart';
import 'package:mui/src/foundation/back_gesture.dart';

part 'sheet_routes.dart';
part 'sheet_scroll.dart';

const double _kSheetActionHeight = 52;
const double _kSheetActionGap = 12;
const double _kSheetPadding = 20;
const double _kPanelTopPadding = 16;

abstract final class MSheet {
  static const double regularWidth = 560;
  static const double wideWidth = 760;

  /// Shows a modal sheet (bottom sheet in touch density, centered dialog in
  /// pointer density).
  ///
  /// [width] and optional fixed [height] are clamped to the space inside
  /// the dialog margins. Touch sheets ignore both dimensions.
  ///
  /// Desktop dialog top spacing is supplied by [MSheetScaffold]; custom
  /// non-scaffold builders own their own top padding.
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool showHandle = true,
    double width = regularWidth,
    double? height,
    EdgeInsets? dialogInsets,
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
          height: height,
          dialogInsets: dialogInsets,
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

  /// Optional controls for a pointer dialog. Touch sheets keep their usual
  /// drag handle and full-width actions.
  final bool showCloseButton;

  /// Pointer-only content insets. A split view can use [slivers] with
  /// [SliverFillRemaining] to fill a fixed-height dialog below the header.
  final EdgeInsets? bodyPadding;
  final EdgeInsets? headerPadding;

  /// A leading action or status hint beside the pointer dialog buttons.
  final Widget? leadingAction;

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
    this.showCloseButton = false,
    this.bodyPadding,
    this.headerPadding,
    this.leadingAction,
  }) : assert((child == null) != (slivers == null));

  static const double _kFoldHeaderBelow = 240;
  static const _bodyKey = ValueKey<String>('_sheet_body');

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
    final pointer = context.theme.density.mode == MuiDensityMode.pointer;
    final hasHeader =
        title != null ||
        subtitle != null ||
        icon != null ||
        (pointer && showCloseButton);

    // A custom pointer header owns its insets even inside the scroll view.
    final separateHeader =
        pointer && (headerPadding != null || bodyPadding != null);
    final header = hasHeader
        ? Padding(
            padding: foldHeader && !separateHeader
                ? EdgeInsets.zero
                : (pointer ? headerPadding : null) ??
                      EdgeInsets.fromLTRB(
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
                if (pointer && showCloseButton)
                  MIconButton(
                    diameter: 28,
                    icon: const Icon(LucideIcons.x, size: 16),
                    tooltip: context.muiL10n.close,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
              ],
            ),
          )
        : null;

    final actionBar = MActionBar<T>(
      actions: actions,
      layout: actionsLayout,
      trailing: pointer,
      height: pointer ? context.theme.density.controlMd : _kSheetActionHeight,
      gap: _kSheetActionGap,
    );
    final padding =
        (pointer ? bodyPadding : null) ??
        EdgeInsets.fromLTRB(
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
                    if (foldHeader && separateHeader && header != null)
                      SliverToBoxAdapter(child: header),
                    SliverPadding(
                      padding: padding,
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          if (foldHeader && !separateHeader && header != null)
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
                  padding: separateHeader ? null : padding,
                  child: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    children: [
                      if (foldHeader && header != null) ...[
                        header,
                        if (!separateHeader) const SizedBox(height: 16),
                      ],
                      KeyedSubtree(
                        key: _bodyKey,
                        child: separateHeader
                            ? Padding(padding: padding, child: child!)
                            : child!,
                      ),
                    ],
                  ),
                ),
        ),
        if (actions.isNotEmpty)
          Padding(
            padding: const .fromLTRB(_kSheetPadding, 16, _kSheetPadding, 16),
            child: pointer && leadingAction != null
                ? Row(
                    spacing: 8,
                    children: [
                      Flexible(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          heightFactor: 1,
                          child: DefaultTextStyle(
                            style: typography.bodySmall.textMuted,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            child: leadingAction!,
                          ),
                        ),
                      ),
                      Expanded(child: actionBar),
                    ],
                  )
                : actionBar,
          ),
      ],
    );
  }
}
