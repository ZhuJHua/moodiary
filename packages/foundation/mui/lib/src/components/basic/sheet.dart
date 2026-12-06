import 'package:flutter/gestures.dart' show Drag, Velocity, VelocityTracker;
import 'package:mui/mui.dart';
import 'package:mui/src/foundation/back_gesture.dart';

part 'sheet_routes.dart';
part 'sheet_scroll.dart';

const double _kSheetActionHeight = 52;
const double _kSheetActionGap = 12;
const double _kSheetPadding = 20;
const double _kPanelTopPadding = 16;

abstract final class MSheet {
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    Object? anchor,
    bool showHandle = true,
    double width = 560,
    AnimationStyle? animationStyle,
    bool barrierDismissible = true,
    bool enableDrag = true,
  }) {
    final windowClass = MWindowClass.of(context);
    final style = MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : animationStyle;
    if (windowClass.isAtLeast(.expanded) && anchor != null) {
      return MPopover.show<T>(
        context,
        anchor: anchor,
        rootNavigator: true,
        animationStyle: style,
        barrierDismissible: barrierDismissible,
        builder: (context) => MPredictiveBack(
          child: Semantics(
            namesRoute: true,
            explicitChildNodes: true,
            label: MuiLocalizations.of(
              context,
              allowFallback: true,
            ).dialogLabel,
            child: Padding(
              padding: const EdgeInsets.only(top: _kPanelTopPadding),
              child: SizedBox(width: width, child: builder(context)),
            ),
          ),
        ),
      );
    }
    final navigator = Navigator.of(context, rootNavigator: true);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final labels = MuiLocalizations.of(context, allowFallback: true);
    final scrim = context.theme.colors.scrim.withValues(alpha: 0.32);
    if (windowClass.isAtLeast(.medium)) {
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
    Object? anchor,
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
      anchor: anchor,
      builder: (sheetContext) => MSheetScaffold<T>(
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
              Container(
                padding: const .symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: sheetContext.theme.colors.surfaceContainerHigh,
                  borderRadius: .circular(sheetContext.theme.radii.lg),
                ),
                child: hero,
              ),
            ...items,
            ?footer,
          ],
        ),
      ),
    );
  }

  static Future<T?> picker<T>(
    BuildContext context, {
    Object? anchor,
    required String title,
    String? subtitle,
    IconData? icon,
    required List<MSheetOption<T>> options,
    T? selected,
    String? cancelLabel,
    Widget? footer,
  }) {
    return MSheet.show<T>(
      context,
      anchor: anchor,
      builder: (sheetContext) => MSheetScaffold<T>(
        title: title,
        subtitle: subtitle,
        icon: icon,
        actions: [MAction(label: cancelLabel ?? sheetContext.muiL10n.cancel)],
        child: Column(
          crossAxisAlignment: .stretch,
          mainAxisSize: .min,
          children: [
            for (final option in options)
              MSheetOptionTile<T>(
                option: option,
                selected: option.value == selected,
                onTap: () => Navigator.of(sheetContext).pop(option.value),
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

class MSheetOptionTile<T> extends StatelessWidget {
  final MSheetOption<T> option;
  final bool selected;
  final VoidCallback? onTap;

  const MSheetOptionTile({
    super.key,
    required this.option,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final foreground = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurface;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        checked: selected,
        inMutuallyExclusiveGroup: true,
        enabled: option.enabled,
        child: Padding(
          padding: const .only(bottom: 6),
          child: MSurface(
            color: selected
                ? scheme.secondaryContainer
                : scheme.surfaceContainerHighest,
            clipBehavior: .antiAlias,
            radius: MuiRadius.md.topLeft.x,
            child: MInkWell(
              semanticButton: false,
              borderRadius: MuiRadius.md,
              onTap: option.enabled ? onTap : null,
              child: Opacity(
                opacity: option.enabled ? 1 : 0.4,
                child: Padding(
                  padding: .symmetric(
                    horizontal: 16,
                    vertical: context.theme.density.mode == MuiInputMode.pointer
                        ? 8
                        : 12,
                  ),
                  child: Row(
                    children: [
                      if (option.leading != null || option.icon != null) ...[
                        option.leading ??
                            Icon(option.icon, size: 20, color: foreground),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          mainAxisSize: .min,
                          children: [
                            Text(
                              option.label,
                              style:
                                  (selected
                                          ? typography.bodyLarge.emphasized
                                          : typography.bodyLarge)
                                      .onSurface
                                      .copyWith(color: foreground),
                            ),
                            if (option.subtitle != null)
                              Text(
                                option.subtitle!,
                                style: selected
                                    ? typography.bodySmall.onPrimaryContainer
                                    : typography.bodySmall.onSurfaceVariant,
                              ),
                          ],
                        ),
                      ),
                      if (selected)
                        Icon(LucideIcons.check, size: 18, color: foreground),
                    ],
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

class MSheetScaffold<T> extends StatelessWidget {
  final String? title;

  final String? subtitle;
  final IconData? icon;
  final bool isDestructive;
  final Widget child;
  final List<MAction<T>> actions;
  final MActionsLayout actionsLayout;

  const MSheetScaffold({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    this.isDestructive = false,
    required this.child,
    this.actions = const [],
    this.actionsLayout = .auto,
  });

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
    final pointer = context.theme.density.mode == MuiInputMode.pointer;

    final header = hasHeader
        ? Padding(
            padding: .symmetric(horizontal: foldHeader ? 0 : _kSheetPadding),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: .circle,
                      color: isDestructive
                          ? scheme.errorContainer
                          : scheme.secondaryContainer,
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: isDestructive
                          ? scheme.onErrorContainer
                          : scheme.onSecondaryContainer,
                    ),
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
                          style: typography.titleLarge.emphasized.onSurface,
                        ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: typography.bodySmall.onSurfaceVariant,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          )
        : null;

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (!foldHeader) ?header,
        Flexible(
          child: SingleChildScrollView(
            padding: .fromLTRB(
              _kSheetPadding,
              hasHeader && !foldHeader ? 16 : 8,
              _kSheetPadding,
              actions.isEmpty ? 16 : 12,
            ),
            child: foldHeader && header != null
                ? Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    children: [header, const SizedBox(height: 16), child],
                  )
                : child,
          ),
        ),
        if (actions.isNotEmpty)
          Container(
            padding: const .fromLTRB(_kSheetPadding, 12, _kSheetPadding, 16),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
            ),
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
