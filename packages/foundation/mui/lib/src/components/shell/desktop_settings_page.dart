import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:mui/mui.dart';

/// The shell reserves the last 32 px of the header for its close button.
class DesktopSettingsPage extends StatelessWidget {
  const DesktopSettingsPage({
    super.key,
    required this.title,
    this.slivers,
    this.child,
    this.parents = const [],
    this.action,
    this.footer,
  }) : assert((child == null) != (slivers == null));
  final String title;
  final List<String> parents;
  final Widget? action;
  final Widget? footer;
  final List<Widget>? slivers;
  final Widget? child;

  static const _kBodyPadding = EdgeInsets.fromLTRB(24, 12, 24, 28);

  @override
  Widget build(BuildContext context) {
    final type = context.theme.typography;
    final colors = context.theme.colors;
    return ColoredBox(
      color: colors.background,
      child: Column(
        children: [
          SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 12, 64, 12),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Row(
                      spacing: 8,
                      children: [
                        for (final (index, label) in parents.indexed) ...[
                          Flexible(
                            child: MInkWell(
                              onTap: () {
                                final navigator = Navigator.of(context);
                                for (
                                  var i = index;
                                  i < parents.length && navigator.canPop();
                                  i++
                                ) {
                                  navigator.pop();
                                }
                              },
                              borderRadius: BorderRadius.circular(
                                MuiRadius.forHeight(32),
                              ),
                              child: SizedBox(
                                height: 32,
                                child: Row(
                                  mainAxisSize: .min,
                                  spacing: 4,
                                  children: [
                                    if (index == 0)
                                      Icon(
                                        LucideIcons.chevronLeft,
                                        size: 16,
                                        color: colors.textMuted,
                                      ),
                                    Flexible(
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: .ellipsis,
                                        style: type.bodyMedium.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Text(
                            '/',
                            style: type.bodyMedium.withColor(colors.border),
                          ),
                        ],
                        Expanded(
                          flex: 2,
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: .ellipsis,
                            style: parents.isEmpty
                                ? type.titlePage.emphasized.text
                                : type.bodyMedium.emphasized.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ?action,
                ],
              ),
            ),
          ),
          Expanded(
            child:
                child ??
                CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: _kBodyPadding,
                      sliver: _TrailingInsetSliver(
                        trailingExtent: _kBodyPadding.bottom,
                        child: SliverMainAxisGroup(slivers: slivers!),
                      ),
                    ),
                  ],
                ),
          ),
          if (footer != null) ...[
            const MDivider(),
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: footer,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class DesktopSettingsFooter extends StatelessWidget {
  const DesktopSettingsFooter({super.key, this.summary, required this.actions});
  final Widget? summary;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Expanded(child: summary ?? const SizedBox.shrink()),
      ...actions,
    ],
  );
}

/// Fits [SliverFillRemaining] inside the outer [SliverPadding].
class _TrailingInsetSliver extends SingleChildRenderObjectWidget {
  const _TrailingInsetSliver({
    required this.trailingExtent,
    required super.child,
  });

  final double trailingExtent;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTrailingInsetSliver(trailingExtent);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTrailingInsetSliver renderObject,
  ) {
    renderObject.trailingExtent = trailingExtent;
  }
}

class _RenderTrailingInsetSliver extends RenderProxySliver {
  _RenderTrailingInsetSliver(this._trailingExtent);

  double _trailingExtent;
  set trailingExtent(double value) {
    if (_trailingExtent == value) return;
    _trailingExtent = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    if (child == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    child!.layout(
      constraints.copyWith(
        viewportMainAxisExtent: math.max(
          0.0,
          constraints.viewportMainAxisExtent - _trailingExtent,
        ),
      ),
      parentUsesSize: true,
    );
    geometry = child!.geometry;
  }
}

class SettingsLink extends StatelessWidget {
  const SettingsLink({
    super.key,
    required this.title,
    required this.onTap,
    this.value,
    this.color,
    this.external = false,
  });
  final String title;
  final VoidCallback onTap;
  final String? value;
  final Color? color;
  final bool external;

  @override
  Widget build(BuildContext context) => MListTile(
    title: title,
    onTap: onTap,
    secondaryTrailing: value == null && color == null
        ? null
        : Row(
            mainAxisSize: .min,
            spacing: 8,
            children: [
              if (color != null)
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(color: color, shape: .circle),
                ),
              if (value != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: Text(
                    value!,
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: context.theme.typography.bodyMedium.textMuted,
                  ),
                ),
            ],
          ),
    trailing: Icon(
      external ? LucideIcons.externalLink : LucideIcons.chevronRight,
    ),
  );
}
