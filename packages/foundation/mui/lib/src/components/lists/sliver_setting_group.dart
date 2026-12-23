import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';
import 'package:mui/src/components/primitives/shape.dart'
    show MSliverClipRSuperellipse;

/// Tells [MListHeader] and [MListTile] they are inside a group.
@internal
class SettingGroupScope extends InheritedWidget {
  const SettingGroupScope({
    super.key,
    this.hideLeadingIcons = true,
    this.dividerIndent,
    required super.child,
  });

  final bool hideLeadingIcons;
  final double? dividerIndent;

  static SettingGroupScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingGroupScope>();

  static bool of(BuildContext context) => maybeOf(context) != null;

  @override
  bool updateShouldNotify(SettingGroupScope oldWidget) =>
      hideLeadingIcons != oldWidget.hideLeadingIcons ||
      dividerIndent != oldWidget.dividerIndent;
}

class MSliverSettingGroup extends StatelessWidget {
  final String? title;
  final bool first;
  final Widget? trailing;

  final List<Widget> children;
  final IndexedWidgetBuilder? _itemBuilder;
  final int? _itemCount;

  final Color? color;

  /// Keeps leading icons in pointer density when they carry state.
  final bool showLeadingIcons;

  /// Pointer row separator inset, e.g. [MListTile.leadingTextInsetOf].
  final double? dividerIndent;

  const MSliverSettingGroup({
    super.key,
    this.title,
    this.first = false,
    this.trailing,
    required this.children,
    this.color,
    this.showLeadingIcons = false,
    this.dividerIndent,
  }) : _itemBuilder = null,
       _itemCount = null;

  const MSliverSettingGroup.builder({
    super.key,
    this.title,
    this.first = false,
    this.trailing,
    required IndexedWidgetBuilder this._itemBuilder,
    required int this._itemCount,
    this.color,
    this.showLeadingIcons = false,
    this.dividerIndent,
  }) : children = const [];

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final list = SliverList.separated(
      itemCount: _itemCount ?? children.length,
      itemBuilder: _itemBuilder ?? (_, index) => children[index],
      separatorBuilder: (_, _) => const MListDivider(),
    );
    final pointer = theme.density.mode == MuiDensityMode.pointer;
    final radius = BorderRadius.circular(theme.containerRadius(.group));
    return SettingGroupScope(
      hideLeadingIcons: !showLeadingIcons,
      dividerIndent: dividerIndent,
      child: SliverMainAxisGroup(
        slivers: [
          if (title case final label?)
            SliverToBoxAdapter(
              child: MListHeader(
                title: label,
                first: first,
                trailing: trailing,
              ),
            ),
          if (pointer)
            list
          else
            MuiRadiusScope(
              radius: radius,
              child: MSliverClipRSuperellipse(
                borderRadius: radius,
                clipOverlap: ClipOverlapBehavior.none,
                sliver: DecoratedSliver(
                  decoration: BoxDecoration(
                    color: color ?? theme.colors.fillSubtle,
                  ),
                  sliver: list,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The box form of [MSliverSettingGroup], for sheets and forms.
class MListGroup extends StatelessWidget {
  final List<Widget> children;
  final Color? color;

  /// Keeps leading icons in pointer density when they carry state.
  final bool showLeadingIcons;

  /// Pointer row separator inset, e.g. [MListTile.leadingTextInsetOf].
  final double? dividerIndent;

  const MListGroup({
    super.key,
    required this.children,
    this.color,
    this.showLeadingIcons = false,
    this.dividerIndent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    if (theme.density.mode == MuiDensityMode.pointer) {
      return SettingGroupScope(
        hideLeadingIcons: !showLeadingIcons,
        dividerIndent: dividerIndent,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0 &&
                  children[i - 1] is! MListHeader &&
                  children[i] is! MListHeader)
                const MListDivider(),
              children[i],
            ],
          ],
        ),
      );
    }
    final radius = BorderRadius.circular(theme.containerRadius(.group));
    return SettingGroupScope(
      hideLeadingIcons: !showLeadingIcons,
      child: MuiRadiusScope(
        radius: radius,
        child: MClip(
          borderRadius: radius,
          child: ColoredBox(
            color: color ?? theme.colors.fill,
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const MListDivider(),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
