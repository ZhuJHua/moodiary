import 'package:flutter/services.dart';
import 'package:flutter_reorderable_grid_view/entities/reorderable_animation_config.dart';
import 'package:flutter_reorderable_grid_view/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

const _kToolbarMorphCurve = Cubic(0.22, 1.0, 0.36, 1.0);

Widget _scaleFadeTransition(Widget child, Animation<double> animation) {
  return FadeTransition(
    opacity: animation,
    child: ScaleTransition(
      scale: Tween<double>(begin: 0.88, end: 1.0).animate(animation),
      child: child,
    ),
  );
}

class DesktopEditorToolbarSettingsPage extends ConsumerStatefulWidget {
  const DesktopEditorToolbarSettingsPage({super.key});

  @override
  ConsumerState<DesktopEditorToolbarSettingsPage> createState() =>
      _DesktopEditorToolbarSettingsPageState();
}

class _DesktopEditorToolbarSettingsPageState
    extends ConsumerState<DesktopEditorToolbarSettingsPage> {
  final _chipFocusNodes = <ToolbarTool, FocusNode>{};

  FocusNode _focusNodeFor(ToolbarTool tool) =>
      _chipFocusNodes.putIfAbsent(tool, FocusNode.new);

  @override
  void dispose() {
    for (final node in _chipFocusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _toggle(List<ToolbarTool> shown, ToolbarTool tool) {
    final next = [...shown];
    if (!next.remove(tool)) {
      next.add(tool);
    }
    DesktopToolbarPrefs.save(next);
  }

  void _move(List<ToolbarTool> shown, int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= shown.length) return;
    final tool = shown[index];
    final keepFocus = _chipFocusNodes[tool]?.hasFocus ?? false;
    final next = [...shown]
      ..removeAt(index)
      ..insert(target, tool);
    DesktopToolbarPrefs.save(next);
    if (keepFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _chipFocusNodes[tool]?.requestFocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final shown = DesktopToolbarPrefs.decode(
      ref.watch(kvValueProvider(MoodiaryKVs.desktopEditorToolbar)),
    );
    final isDefault = DesktopToolbarPrefs.isDefault(shown);
    final chipRadius = BorderRadius.circular(MuiRadius.forHeight(32));
    final stageItems = <String>[
      '_leading',
      for (final tool in shown) tool.name,
      '_trailing',
    ];

    return DesktopSettingsPage(
      title: context.l10n.editor.toolbar.settingsTitle,
      parents: [context.l10n.app.settingsDiaryAndEditor],
      action: MButton(
        label: context.l10n.editor.toolbar.resetDefault,
        variant: .neutral,
        icon: const Icon(LucideIcons.rotateCcw, size: 16),
        onPressed: isDefault ? null : DesktopToolbarPrefs.reset,
      ),
      slivers: [
        MSliverSettingGroup(
          first: true,
          title:
              '${context.l10n.editor.toolbarCurrentLayout}  ${context.l10n.editor.enabledToolCount(count: shown.length)}',
          trailing: Text(
            context.l10n.editor.toolbarDragHint,
            style: typography.bodySmall.textMuted,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: DecoratedBox(
                decoration: MuiShape.decoration(
                  color: colors.fillSubtle,
                  borderRadius: theme.containerBorderRadius(.group),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: ReorderableBuilder<String>.wrap(
                    longPressDelay: Duration.zero,
                    lockedIndices: [0, shown.length + 1],
                    dragChildBoxDecoration: BoxDecoration(
                      borderRadius: chipRadius,
                      boxShadow: [
                        BoxShadow(
                          color: colors.shadow.withValues(alpha: 0.16),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    animationConfig: const ReorderableAnimationConfig(
                      positionChangeDuration: Duration(milliseconds: 220),
                      draggingPositionChangeDuration: Duration(
                        milliseconds: 180,
                      ),
                      releasedItemDuration: Duration(milliseconds: 160),
                      defaultAnimationCurve: _kToolbarMorphCurve,
                      insert: ReorderableItemTransition(
                        duration: Duration(milliseconds: 220),
                        curve: _kToolbarMorphCurve,
                        builder: _scaleFadeTransition,
                      ),
                      remove: ReorderableItemTransition(
                        duration: Duration(milliseconds: 170),
                        curve: Curves.easeOutCubic,
                        builder: _scaleFadeTransition,
                      ),
                      dragFeedback: ReorderableItemTransition(
                        duration: Duration(milliseconds: 140),
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                    onReorder: (reorderFunction) {
                      final reordered = reorderFunction(stageItems);
                      if (reordered.length <= 2) return;
                      final middle = reordered.sublist(1, reordered.length - 1);
                      DesktopToolbarPrefs.save(
                        DesktopToolbarPrefs.decode(middle),
                      );
                    },
                    children: [
                      _FixedAnchorChip(
                        key: const ValueKey<String>('_leading'),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            Icon(
                              LucideIcons.undo2,
                              size: 14,
                              color: colors.textMuted,
                            ),
                            Icon(
                              LucideIcons.redo2,
                              size: 14,
                              color: colors.textMuted,
                            ),
                            const SizedBox(
                              height: 12,
                              child: MDivider.vertical(space: 2),
                            ),
                            Text(
                              context.l10n.editor.toolbar.paragraph,
                              style: typography.bodySmall.textMuted,
                            ),
                            Icon(
                              LucideIcons.chevronDown,
                              size: 12,
                              color: colors.textMuted,
                            ),
                          ],
                        ),
                      ),
                      for (var i = 0; i < shown.length; i++)
                        _ActiveToolbarChip(
                          key: ValueKey<String>(shown[i].name),
                          tool: shown[i],
                          focusNode: _focusNodeFor(shown[i]),
                          onRemove: () => _toggle(shown, shown[i]),
                          onMoveLeft: i > 0 ? () => _move(shown, i, -1) : null,
                          onMoveRight: i + 1 < shown.length
                              ? () => _move(shown, i, 1)
                              : null,
                        ),
                      _FixedAnchorChip(
                        key: const ValueKey<String>('_trailing'),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 4,
                          children: [
                            Icon(
                              LucideIcons.plus,
                              size: 13,
                              color: colors.textMuted,
                            ),
                            Text(
                              context.l10n.editor.toolbar.insert,
                              style: typography.bodySmall.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ],
                    builder: (children) => Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: children,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        for (final group in DesktopToolbarGroup.values)
          MSliverSettingGroup(
            title: group.label(context),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 460 ? 4 : 3;
                    const gap = 8.0;
                    final tileWidth =
                        (constraints.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final tool in DesktopToolbarPrefs.toolsOf(group))
                          SizedBox(
                            width: tileWidth,
                            child: _ToolToggleTile(
                              tool: tool,
                              selected: shown.contains(tool),
                              onTap: () => _toggle(shown, tool),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _FixedAnchorChip extends StatelessWidget {
  const _FixedAnchorChip({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return DecoratedBox(
      decoration: MuiShape.decoration(
        borderRadius: BorderRadius.circular(MuiRadius.forHeight(32)),
        side: BorderSide(color: colors.border),
      ),
      child: SizedBox(
        height: 32,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(widthFactor: 1, child: child),
        ),
      ),
    );
  }
}

class _ActiveToolbarChip extends StatelessWidget {
  const _ActiveToolbarChip({
    super.key,
    required this.tool,
    required this.focusNode,
    required this.onRemove,
    this.onMoveLeft,
    this.onMoveRight,
  });

  final ToolbarTool tool;
  final FocusNode focusNode;
  final VoidCallback onRemove;
  final VoidCallback? onMoveLeft;
  final VoidCallback? onMoveRight;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final label = tool.label(context);
    final radius = BorderRadius.circular(MuiRadius.forHeight(32));
    final removeRadius = BorderRadius.circular(MuiRadius.forHeight(20));
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
            ?onMoveLeft,
        const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true):
            ?onMoveRight,
      },
      child: Focus(
        focusNode: focusNode,
        child: ListenableBuilder(
          listenable: focusNode,
          builder: (context, child) {
            final focused = focusNode.hasPrimaryFocus;
            return MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: DecoratedBox(
                decoration: MuiShape.decoration(
                  color: colors.background,
                  borderRadius: radius,
                  side: BorderSide(
                    color: focused ? colors.focus : colors.border,
                    width: focused ? theme.borders.focusRing : 1,
                  ),
                ),
                child: child,
              ),
            );
          },
          child: SizedBox(
            height: 32,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 5, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  DesktopToolbarGlyph(
                    tool: tool,
                    color: colors.text,
                    iconSize: 15,
                  ),
                  Text(label, style: typography.bodySmall.emphasized.text),
                  MTooltip(
                    message: context.l10n.editor.toolbar.remove,
                    child: MInkWell(
                      borderRadius: removeRadius,
                      hoverColor: colors.fillHover,
                      pressedColor: colors.fillPressed,
                      onTap: onRemove,
                      child: SizedBox.square(
                        dimension: 20,
                        child: Center(
                          child: Icon(
                            LucideIcons.x,
                            size: 13,
                            color: colors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolToggleTile extends StatelessWidget {
  const _ToolToggleTile({
    required this.tool,
    required this.selected,
    required this.onTap,
  });

  final ToolbarTool tool;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final radius = BorderRadius.circular(MuiRadius.forHeight(36));
    final label = tool.label(context);
    final fg = selected ? colors.onSelected : colors.text;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        decoration: MuiShape.decoration(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? colors.borderHover : colors.border,
          ),
        ),
        child: MInkWell(
          semanticButton: false,
          borderRadius: radius,
          backgroundColor: selected ? colors.selected : colors.background,
          hoverColor: selected ? colors.selected : colors.fill,
          pressedColor: colors.fillPressed,
          onTap: onTap,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                spacing: 8,
                children: [
                  SizedBox(
                    width: 18,
                    child: Center(
                      child: DesktopToolbarGlyph(
                        tool: tool,
                        color: selected ? colors.onSelected : colors.textMuted,
                        iconSize: 15,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (selected
                                  ? typography.bodySmall.emphasized
                                  : typography.bodySmall)
                              .withColor(fg),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    switchInCurve: _kToolbarMorphCurve,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: _scaleFadeTransition,
                    child: selected
                        ? Icon(
                            LucideIcons.check,
                            key: const ValueKey<bool>(true),
                            size: 14,
                            color: colors.accentText,
                          )
                        : Icon(
                            LucideIcons.plus,
                            key: const ValueKey<bool>(false),
                            size: 14,
                            color: colors.textMuted,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
