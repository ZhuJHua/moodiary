import 'dart:math';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'context_items.dart';
import 'edge_fade_scroll.dart';
import 'editor_state.dart';
import 'mobile_toolbar_button.dart';
import 'toolbar_button.dart';
import 'toolbar_tools.dart';

// Keeps the tools mounted when a photo selection appears.
final _noPhotos = ValueNotifier<void>(null);

// Around the row and between its buttons.
const _gap = 4.0;
const _minTool = 36.0;

class MobileEditorToolbar extends StatelessWidget {
  final ToolbarContextKind contextKind;
  final MobilePhotoSelection? photos;
  final VoidCallback? onInsertPhotos;
  final bool preview;
  final bool recordingPanel;
  final EditorNodeType? blockType;
  final List<Widget> contextItems;
  final List<ToolbarTool> tools;
  final ToolbarButtonTone Function(ToolbarTool tool) toneOf;
  final bool Function(ToolbarTool tool) enabledOf;
  final ValueChanged<ToolbarTool> onTool;
  final bool keyboardShown;
  final VoidCallback onKeyboardToggle;

  const MobileEditorToolbar({
    super.key,
    this.contextKind = .none,
    this.preview = false,
    this.photos,
    this.onInsertPhotos,
    this.recordingPanel = false,
    this.blockType,
    this.contextItems = const [],
    required this.tools,
    required this.toneOf,
    required this.enabledOf,
    required this.onTool,
    required this.keyboardShown,
    required this.onKeyboardToggle,
  });

  Widget _icon(MobileToolIcon icon) =>
      preview ? ExcludeSemantics(child: IgnorePointer(child: icon)) : icon;

  // Tools fill the row. When they do not fit, the edge cuts one in half, so the
  // row visibly continues.
  static double _toolWidth(double room, int count) {
    final fit = (room + _gap) / max(1, count) - _gap;
    if (fit >= _minTool || room <= 0) return max(fit, _minTool);
    final shown = (room / 44).floor() + .5;
    return (room / shown - _gap).clamp(_minTool, 44);
  }

  Widget _button(BuildContext context, ToolbarTool tool) {
    final selected = toneOf(tool) != .plain;
    return _icon(
      MobileToolIcon(
        icon: tool.icon,
        label: tool.label(context),
        selected: selected,
        primary: selected && tool == .insert,
        onTap: enabledOf(tool) ? () => onTool(tool) : null,
        tile: tool == .insert,
      ),
    );
  }

  Widget _tools(BuildContext context, BoxConstraints constraints) {
    final motion = context.theme.motion;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final replaced = contextKind.replacesTools;
    final room = constraints.maxWidth;
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : motion.enter,
      // The old row is gone before the new one shows.
      switchInCurve: const Interval(.4, 1),
      switchOutCurve: const Interval(.6, 1),
      layoutBuilder: mobileToolbarTransitionLayout,
      child: EdgeFadeScroll(
        key: ValueKey(replaced ? (contextKind, blockType) : null),
        child: replaced && contextItems.isNotEmpty
            ? _blockRow(room)
            : _toolRow(context, room, reduce ? Duration.zero : motion.enter),
      ),
    );
  }

  Widget _blockRow(double room) => ConstrainedBox(
    constraints: BoxConstraints(minWidth: room),
    child: IntrinsicWidth(
      child: Row(
        spacing: _gap,
        children: [
          for (final item in contextItems)
            item is MobileToolIcon ? Expanded(child: item) : item,
        ],
      ),
    ),
  );

  // The tools stay in place while the context's own buttons open among them.
  Widget _toolRow(BuildContext context, double room, Duration duration) {
    // List buttons open beside the task tool, which keeps it under the finger.
    final beside = contextKind == .list && tools.contains(ToolbarTool.task);
    final curve = context.theme.motion.enterCurve;
    final group = contextItems.length * (_minTool + _gap);
    Widget slot({required bool open, required bool leading}) => _ContextSlot(
      items: open ? contextItems : const [],
      leadingGap: leading,
      duration: duration,
      curve: curve,
    );
    return TweenAnimationBuilder<double>(
      duration: duration,
      curve: curve,
      tween: Tween(end: _toolWidth(room - group, tools.length)),
      builder: (context, width, _) => Row(
        children: [
          slot(open: !beside, leading: false),
          for (final (i, tool) in tools.indexed) ...[
            if (i > 0) const SizedBox(width: _gap),
            SizedBox(
              key: ValueKey(tool),
              width: width,
              child: _button(context, tool),
            ),
            if (tool == .task) slot(open: beside, leading: true),
          ],
        ],
      ),
    );
  }

  Widget _middle(BuildContext context) {
    final selection = photos;
    final tools = Padding(
      padding: const .all(_gap),
      child: LayoutBuilder(builder: _tools),
    );
    return ListenableBuilder(
      listenable: selection ?? _noPhotos,
      child: tools,
      builder: (context, tools) {
        final count = selection?.count ?? 0;
        return AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : context.theme.motion.enter,
          layoutBuilder: mobileToolbarTransitionLayout,
          child: count == 0 ? tools : _selection(context, selection!, count),
        );
      },
    );
  }

  Widget _selection(
    BuildContext context,
    MobilePhotoSelection selection,
    int count,
  ) {
    final t = context.l10n.picker;
    final theme = context.theme;
    final style = theme.typography.labelLarge;
    return Padding(
      padding: const .all(_gap),
      child: Row(
        spacing: _gap,
        children: [
          MobileToolIcon(
            icon: LucideIcons.x,
            label: context.l10n.common.cancel,
            onTap: selection.clear,
          ),
          Expanded(
            child: Text(
              t.selected(count: count),
              maxLines: 1,
              overflow: .ellipsis,
              style: style.withColor(theme.colors.text).tabular,
            ),
          ),
          MobileToolbarButton(
            label: t.insert,
            surface: .tool,
            primary: true,
            textRole: style.emphasized,
            onTap: onInsertPhotos,
            child: Container(
              height: 40,
              padding: const .symmetric(horizontal: 20),
              alignment: .center,
              child: Text(t.insert),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final b = theme.colors.blocks;
    final t = context.l10n.editor.toolbar;
    final showInsert = recordingPanel || !contextKind.replacesTools;
    return ExcludeFocus(
      child: Padding(
        padding: const .all(8),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  TweenAnimationBuilder<double>(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : theme.motion.enter,
                    curve: theme.motion.enterCurve,
                    tween: Tween(end: showInsert ? 1 : 0),
                    builder: (_, value, child) => value == 0
                        ? const SizedBox.shrink()
                        : IgnorePointer(
                            ignoring: !showInsert,
                            child: Align(
                              widthFactor: value,
                              alignment: .centerLeft,
                              child: Opacity(
                                opacity: value,
                                child: Transform.scale(
                                  scale: value,
                                  child: child,
                                ),
                              ),
                            ),
                          ),
                    child: Padding(
                      padding: const .only(right: 8),
                      child: recordingPanel
                          ? MobileToolIcon(
                              icon: LucideIcons.arrowLeft,
                              label: t.insert,
                              onTap: () => onTool(.insert),
                              tile: true,
                            )
                          : _button(context, .insert),
                    ),
                  ),
                  Expanded(
                    child:
                        tools.isEmpty && contextItems.isEmpty && photos == null
                        ? const SizedBox.shrink()
                        : DecoratedBox(
                            decoration: ShapeDecoration(
                              color: b.fill,
                              shape: StadiumBorder(
                                side: BorderSide(color: b.border),
                              ),
                            ),
                            child: _middle(context),
                          ),
                  ),
                  const SizedBox(width: 8),
                  _icon(
                    MobileToolIcon(
                      icon: keyboardShown
                          ? LucideIcons.chevronDown
                          : LucideIcons.keyboard,
                      label: keyboardShown ? t.hideKeyboard : t.showKeyboard,
                      onTap: onKeyboardToggle,
                      tile: true,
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

class _ContextSlot extends StatefulWidget {
  const _ContextSlot({
    required this.items,
    required this.leadingGap,
    required this.duration,
    required this.curve,
  });

  final List<Widget> items;
  final bool leadingGap;
  final Duration duration;
  final Curve curve;

  @override
  State<_ContextSlot> createState() => _ContextSlotState();
}

class _ContextSlotState extends State<_ContextSlot> {
  // Still shown while the slot closes.
  late List<Widget> _shown = widget.items;

  @override
  void didUpdateWidget(_ContextSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.isNotEmpty) _shown = widget.items;
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.items.isNotEmpty;
    final full = _shown.length * (_minTool + _gap);
    return TweenAnimationBuilder<double>(
      duration: widget.duration,
      curve: widget.curve,
      tween: Tween(end: open ? full : 0),
      builder: (_, width, child) {
        if (width <= 0) return const SizedBox.shrink();
        final gap = min(_gap, width);
        return Container(
          width: width - gap,
          height: 40,
          margin: widget.leadingGap ? .only(left: gap) : .only(right: gap),
          clipBehavior: .antiAlias,
          decoration: ShapeDecoration(
            color: context.theme.colors.blocks.group,
            shape: const StadiumBorder(),
          ),
          child: Opacity(
            opacity: (width / full).clamp(0, 1),
            child: OverflowBox(
              alignment: .centerLeft,
              maxWidth: full - _gap,
              child: child,
            ),
          ),
        );
      },
      child: IgnorePointer(
        ignoring: !open,
        child: ExcludeSemantics(
          excluding: !open,
          child: Row(spacing: _gap, children: _shown),
        ),
      ),
    );
  }
}

// Keep outgoing rows mounted so their entry animations never restart on exit.
Widget mobileToolbarTransitionLayout(Widget? current, List<Widget> previous) {
  return Stack(
    fit: .expand,
    children: [
      for (final layer in [...previous, ?current])
        ExcludeSemantics(
          key: layer.key,
          excluding: layer != current,
          child: IgnorePointer(ignoring: layer != current, child: layer),
        ),
    ],
  );
}
