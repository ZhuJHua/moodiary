import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/controls/m_button.dart'
    show MIconButtonScope;

class MAppBar extends StatelessWidget implements PreferredSizeWidget {
  const MAppBar({
    super.key,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.leadingWidth,
    this.title,
    this.titleSpacing,
    this.actions = const [],
  });

  static const _touchHeight = 56.0;
  static const _pointerHeight = 48.0;

  final Widget? leading;
  final bool automaticallyImplyLeading;
  final double? leadingWidth;
  final Widget? title;
  final double? titleSpacing;
  final List<Widget> actions;

  static double toolbarHeightOf(BuildContext context) =>
      context.theme.density.mode == .pointer ? _pointerHeight : _touchHeight;

  /// Upper bound across density modes; the rendered height is
  /// [toolbarHeightOf] (56 in touch, 48 in pointer) and [MScaffold] measures
  /// the laid-out bar rather than tightening it to [preferredSize].
  @override
  Size get preferredSize => const Size.fromHeight(_touchHeight);

  Widget? _resolveLeading(BuildContext context) {
    if (leading != null || !automaticallyImplyLeading) return leading;
    final route = ModalRoute.of(context);
    if (route == null || !route.impliesAppBarDismissal) return null;
    final close = route is PageRoute && route.fullscreenDialog;
    final strings = MuiLocalizations.of(context, allowFallback: true);
    final label = close ? strings.close : strings.back;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return MIconButton(
      tooltip: label,
      icon: Icon(
        close
            ? LucideIcons.x
            : rtl
            ? LucideIcons.arrowRight
            : LucideIcons.arrowLeft,
        semanticLabel: label,
      ),
      onPressed: () => Navigator.maybePop(context),
    );
  }

  /// Bar icons are primary content: text color at the large icon size. The
  /// title slot keeps its own icons (a search field's are secondary).
  static Widget _icons(MuiThemeData theme, Widget child) => IconTheme.merge(
    data: IconThemeData(color: theme.colors.text, size: theme.density.iconLg),
    child: MIconButtonScope(
      color: theme.colors.text,
      iconSize: theme.density.iconLg,
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final leadingWidget = _resolveLeading(context);
    final namesRoute = switch (theme.platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => null,
      _ => true,
    };
    final titleWidget = title;
    final toolbar = CustomMultiChildLayout(
      delegate: _ToolbarLayout(
        direction: Directionality.of(context),
        spacing: titleSpacing ?? (leadingWidget == null ? 16 : 4),
      ),
      children: [
        if (leadingWidget != null)
          LayoutId(
            id: _ToolbarSlot.leading,
            child: SizedBox(
              width: leadingWidth ?? theme.density.hitTarget + 8,
              child: Center(child: _icons(theme, leadingWidget)),
            ),
          ),
        if (titleWidget != null)
          LayoutId(
            id: _ToolbarSlot.title,
            child: Semantics(
              header: true,
              namesRoute: namesRoute,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.34,
                child: DefaultTextStyle(
                  style: theme.typography.titleLarge.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: titleWidget,
                ),
              ),
            ),
          ),
        if (actions.isNotEmpty)
          LayoutId(
            id: _ToolbarSlot.actions,
            child: _icons(
              theme,
              Row(mainAxisSize: MainAxisSize.min, children: actions),
            ),
          ),
      ],
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemOverlayStyleOf(theme.brightness),
      child: ColoredBox(
        color: theme.colors.background,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: toolbarHeightOf(context),
            child: DefaultTextStyle(
              style: theme.typography.bodyMedium.text,
              child: toolbar,
            ),
          ),
        ),
      ),
    );
  }
}

enum _ToolbarSlot { leading, title, actions }

class _ToolbarLayout extends MultiChildLayoutDelegate {
  _ToolbarLayout({required this.direction, required this.spacing});

  final TextDirection direction;
  final double spacing;

  @override
  void performLayout(Size size) {
    void place(_ToolbarSlot slot, Size child, double start) {
      positionChild(
        slot,
        Offset(
          direction == TextDirection.ltr
              ? start
              : size.width - start - child.width,
          (size.height - child.height) / 2,
        ),
      );
    }

    final constraints = BoxConstraints(maxHeight: size.height);
    var start = spacing;
    var end = size.width - 4;
    if (hasChild(_ToolbarSlot.leading)) {
      final leading = layoutChild(_ToolbarSlot.leading, constraints);
      place(_ToolbarSlot.leading, leading, 4);
      start += 4 + leading.width;
    }
    if (hasChild(_ToolbarSlot.actions)) {
      final actions = layoutChild(_ToolbarSlot.actions, constraints);
      end -= actions.width;
      place(_ToolbarSlot.actions, actions, end);
    }
    if (hasChild(_ToolbarSlot.title)) {
      final title = layoutChild(
        _ToolbarSlot.title,
        constraints.copyWith(maxWidth: math.max(0, end - start)),
      );
      place(_ToolbarSlot.title, title, start);
    }
  }

  @override
  bool shouldRelayout(_ToolbarLayout oldDelegate) =>
      direction != oldDelegate.direction || spacing != oldDelegate.spacing;
}
