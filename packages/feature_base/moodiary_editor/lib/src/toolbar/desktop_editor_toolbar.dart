import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

enum DesktopToolbarMenu { paragraph, insert, more }

enum _MoreAction { find, ask, share, undo, redo, customize }

class DesktopEditorToolbar extends StatelessWidget {
  const DesktopEditorToolbar({
    super.key,
    required this.controller,
    required this.tools,
    required this.editing,
    required this.saveStatus,
    required this.sessionSavedAt,
    required this.writing,
    required this.openMenu,
    required this.onMenuOpen,
    required this.onCustomizeToolbar,
    required this.onShare,
    required this.onAsk,
  });

  final MoodiaryEditorController controller;
  final List<ToolbarTool> tools;
  final bool editing;
  final String saveStatus;
  final DateTime? sessionSavedAt;
  final bool writing;
  final DesktopToolbarMenu? openMenu;
  final ValueChanged<DesktopToolbarMenu?> onMenuOpen;
  final VoidCallback? onCustomizeToolbar;
  final ValueChanged<BuildContext>? onShare;
  final VoidCallback? onAsk;

  Future<void> _refocusAfterMenu() async {
    WidgetsBinding.instance.ensureVisualUpdate();
    await WidgetsBinding.instance.endOfFrame;
    await controller.focus();
    final settled = Completer<void>();
    scheduleMicrotask(settled.complete);
    await settled.future;
  }

  Future<void> _insert(BuildContext anchor) async {
    final wasWriting = writing;
    final t = anchor.l10n.editor.toolbar;
    final platform = anchor.theme.platform;
    MMenuEntry<InsertItem> item(InsertItem value) => MMenuEntry(
      value: value,
      icon: value.icon,
      label: value == .gallery ? t.image : value.label(anchor),
      trailingText: value == .diaryLink ? '[[' : null,
      shortcut: switch (value) {
        .gallery => MKeys.primary(
          LogicalKeyboardKey.keyP,
          shift: true,
          platform: platform,
        ),
        _ => null,
      },
    );
    await controller.holdSelection();
    if (!anchor.mounted) {
      controller.clearHeldSelection();
      return;
    }
    onMenuOpen(.insert);
    try {
      final picked = await MMenu.show<InsertItem>(
        anchor,
        entries: [
          MMenuHeader(t.mediaAndFiles),
          item(.gallery),
          item(.video),
          item(.record),
          item(.audio),
          item(.attachment),
          const MMenuDivider(),
          MMenuHeader(t.blocks),
          item(.diaryLink),
          if (!controller.state.value.inTable) item(.table),
          item(.codeBlock),
          item(.divider),
        ],
      );
      if (picked == null) {
        controller.clearHeldSelection();
      } else {
        if (picked.media && wasWriting) {
          await _refocusAfterMenu();
          if (!anchor.mounted) return;
        }
        controller.insertItem?.call(picked);
      }
    } finally {
      onMenuOpen(null);
    }
  }

  void _runTool(BuildContext context, ToolbarTool tool) {
    if (tool.command case final command?) {
      _exec(command);
    } else if (tool.media case final item?) {
      controller.insertItem?.call(item);
    } else if (tool == .link) {
      unawaited(controller.editLink(context));
    }
  }

  Future<void> _more(
    BuildContext anchor, {
    required Iterable<ToolbarTool> overflow,
  }) async {
    final state = controller.state.value;
    final findOpen = controller.searchOpen.value;
    final wasWriting = writing;
    if (wasWriting) {
      await controller.holdSelection();
      if (!anchor.mounted) {
        controller.clearHeldSelection();
        return;
      }
    }
    onMenuOpen(.more);
    try {
      final picked = await MMenu.show<Object>(
        anchor,
        alignEnd: true,
        entries: [
          for (final tool in overflow)
            MMenuEntry(
              value: tool,
              icon: tool.icon,
              label: tool.label(anchor),
              enabled: editing && state.isToolEnabled(tool),
              selected: state.isToolActive(tool),
            ),
          if (overflow.isNotEmpty) const MMenuDivider(),
          MMenuEntry(
            value: _MoreAction.find,
            label: anchor.l10n.editor.toolbar.find,
            icon: LucideIcons.search,
            selected: findOpen,
          ),
          if (onAsk != null)
            MMenuEntry(
              value: _MoreAction.ask,
              label: anchor.l10n.diary.askAssistant,
              icon: LucideIcons.botMessageSquare,
            ),
          if (onShare != null)
            MMenuEntry(
              value: _MoreAction.share,
              label: anchor.l10n.diary.exportDiary,
              icon: LucideIcons.share,
            ),
          if (editing) ...[
            const MMenuDivider(),
            MMenuEntry(
              value: _MoreAction.undo,
              label: anchor.l10n.editor.toolbar.undo,
              icon: LucideIcons.undo2,
              enabled: state.canUndo,
            ),
            MMenuEntry(
              value: _MoreAction.redo,
              label: anchor.l10n.editor.toolbar.redo,
              icon: LucideIcons.redo2,
              enabled: state.canRedo,
            ),
          ],
          if (onCustomizeToolbar != null) ...[
            const MMenuDivider(),
            MMenuEntry(
              value: _MoreAction.customize,
              label: anchor.l10n.editor.customizeToolbar,
              icon: LucideIcons.slidersHorizontal,
            ),
          ],
        ],
      );
      switch (picked) {
        case null:
          if (wasWriting) controller.clearHeldSelection();
        case final ToolbarTool tool:
          if (wasWriting) await _refocusAfterMenu();
          if (anchor.mounted) _runTool(anchor, tool);
        case _MoreAction.find:
          if (findOpen) {
            if (wasWriting) controller.clearHeldSelection();
            unawaited(controller.closeSearch());
          } else {
            if (wasWriting) {
              await _refocusAfterMenu();
              if (!anchor.mounted) return;
            }
            controller.openSearch();
          }
        case _MoreAction.undo:
          _exec(.undo);
          if (wasWriting) unawaited(controller.focus());
        case _MoreAction.redo:
          _exec(.redo);
          if (wasWriting) unawaited(controller.focus());
        case _MoreAction.ask:
          if (wasWriting) controller.clearHeldSelection();
          onAsk?.call();
        case _MoreAction.share:
          if (wasWriting) controller.clearHeldSelection();
          if (anchor.mounted) onShare?.call(anchor);
        case _MoreAction.customize:
          if (wasWriting) controller.clearHeldSelection();
          onCustomizeToolbar?.call();
      }
    } finally {
      onMenuOpen(null);
    }
  }

  Future<void> _paragraph(BuildContext anchor) async {
    final platform = anchor.theme.platform;
    await controller.holdSelection();
    if (!anchor.mounted) {
      controller.clearHeldSelection();
      return;
    }
    onMenuOpen(.paragraph);
    final int? level;
    try {
      level = await MMenu.show<int>(
        anchor,
        selected: controller.state.value.block.headingLevel ?? 0,
        entries: [
          MMenuEntry(
            value: 0,
            label: anchor.l10n.editor.toolbar.paragraph,
            shortcut: MKeys.primary(
              LogicalKeyboardKey.digit0,
              alt: true,
              platform: platform,
            ),
          ),
          MMenuEntry(
            value: 1,
            label: anchor.l10n.editor.heading1,
            shortcut: MKeys.primary(
              LogicalKeyboardKey.digit1,
              alt: true,
              platform: platform,
            ),
          ),
          MMenuEntry(
            value: 2,
            label: anchor.l10n.editor.heading2,
            shortcut: MKeys.primary(
              LogicalKeyboardKey.digit2,
              alt: true,
              platform: platform,
            ),
          ),
          MMenuEntry(
            value: 3,
            label: anchor.l10n.editor.heading3,
            shortcut: MKeys.primary(
              LogicalKeyboardKey.digit3,
              alt: true,
              platform: platform,
            ),
          ),
        ],
      );
    } finally {
      onMenuOpen(null);
    }
    if (level == null) {
      controller.clearHeldSelection();
      return;
    }
    if (level == 0) {
      _exec(.setParagraph);
    } else if (controller.state.value.block.headingLevel == level) {
      unawaited(controller.focus());
    } else {
      _exec(.setHeading, {'level': level});
    }
  }

  void _exec(EditorCommand command, [Map<String, Object?>? args]) {
    unawaited(controller.exec(command, args));
  }

  static const _buttonSize = 26.0;
  static const _gap = 2.0;
  static const _padding = 4.0;
  static const _chevronSize = 12.0;
  static const _chevronGap = 3.0;
  static const _plusSize = 14.0;
  static const _dividerWidth = 13.0;
  static const _divider = SizedBox(
    width: _dividerWidth,
    height: 16,
    child: Center(child: MDivider.vertical(space: 1)),
  );

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final toolbar = context.l10n.editor.toolbar;
    final radius = BorderRadius.circular(MuiRadius.forHeight(_buttonSize));

    return ExcludeFocus(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onSecondaryTapUp: onCustomizeToolbar == null
            ? null
            : (details) {
                unawaited(
                  MMenu.showAt<void>(
                    context,
                    details.globalPosition,
                    entries: [
                      MMenuEntry(
                        value: null,
                        label: context.l10n.editor.customizeToolbar,
                        icon: LucideIcons.slidersHorizontal,
                        onSelected: onCustomizeToolbar,
                      ),
                    ],
                  ),
                );
              },
        child: Container(
          height: DesktopPaneHeader.height,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Row(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => ListenableBuilder(
                    listenable: Listenable.merge([
                      controller.state,
                      controller.searchOpen,
                    ]),
                    builder: (context, _) {
                      final state = controller.state.value;
                      final findOpen = controller.searchOpen.value;
                      ShortcutActivator primary(
                        LogicalKeyboardKey key, {
                        bool shift = false,
                        bool alt = false,
                      }) => MKeys.primary(
                        key,
                        shift: shift,
                        alt: alt,
                        platform: theme.platform,
                      );

                      Widget button({
                        ShortcutActivator? shortcut,
                        Key? key,
                        required String tooltip,
                        required bool active,
                        required VoidCallback? onPressed,
                        required Widget child,
                      }) {
                        final fg = onPressed == null
                            ? theme.disabledForeground
                            : active
                            ? colors.text
                            : colors.textMuted;
                        return MTooltip(
                          key: key,
                          message: tooltip,
                          shortcut: shortcut,
                          child: MInkWell(
                            enabled: onPressed != null,
                            onTap: onPressed,
                            borderRadius: radius,
                            backgroundColor: active
                                ? colors.selected
                                : MColors.transparent,
                            hoverColor: active ? colors.selected : colors.fill,
                            pressedColor: active
                                ? colors.selected
                                : colors.fillHover,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: _buttonSize,
                                minHeight: _buttonSize,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: _padding,
                                ),
                                child: Center(
                                  heightFactor: 1,
                                  child: IconTheme.merge(
                                    data: IconThemeData(size: 16, color: fg),
                                    child: DefaultTextStyle(
                                      style: typography.bodySmall.withColor(fg),
                                      child: child,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }

                      Widget toolButton(ToolbarTool tool) {
                        final active = state.isToolActive(tool);
                        final enabled = editing && state.isToolEnabled(tool);
                        return button(
                          key: ValueKey(tool),
                          tooltip: tool.label(context),
                          shortcut: switch (tool) {
                            .bold => primary(LogicalKeyboardKey.keyB),
                            .italic => primary(LogicalKeyboardKey.keyI),
                            .underline => primary(LogicalKeyboardKey.keyU),
                            .strike => primary(
                              LogicalKeyboardKey.keyS,
                              shift: true,
                            ),
                            .highlight => primary(
                              LogicalKeyboardKey.keyH,
                              shift: true,
                            ),
                            .inlineCode => primary(LogicalKeyboardKey.keyE),
                            .link when enabled && state.textSelected => primary(
                              LogicalKeyboardKey.keyK,
                            ),
                            .orderedList => primary(
                              LogicalKeyboardKey.digit7,
                              shift: true,
                            ),
                            .bulletList => primary(
                              LogicalKeyboardKey.digit8,
                              shift: true,
                            ),
                            .task => primary(
                              LogicalKeyboardKey.digit9,
                              shift: true,
                            ),
                            .codeBlock => primary(
                              LogicalKeyboardKey.keyC,
                              alt: true,
                            ),
                            .image => primary(
                              LogicalKeyboardKey.keyP,
                              shift: true,
                            ),
                            _ => null,
                          },
                          active: active,
                          onPressed: enabled
                              ? () => _runTool(context, tool)
                              : null,
                          child: SizedBox(
                            width: _buttonSize - 2 * _padding,
                            child: FittedBox(
                              fit: .scaleDown,
                              child: DesktopToolbarGlyph(tool: tool),
                            ),
                          ),
                        );
                      }

                      final blockLabel = state.block.headingLevel == null
                          ? toolbar.paragraph
                          : 'H${state.block.headingLevel}';

                      double textWidth(String text) => TextPainter.computeWidth(
                        text: TextSpan(
                          text: text,
                          style: typography.bodySmall.text,
                        ),
                        textDirection: Directionality.of(context),
                        textScaler: MediaQuery.textScalerOf(context),
                      ).ceilToDouble();

                      bool startsGroup(int i) =>
                          i == 0 ||
                          DesktopToolbarPrefs.groupOf(tools[i - 1]) !=
                              DesktopToolbarPrefs.groupOf(tools[i]);

                      const buttonSlot = _buttonSize + _gap;
                      const divider = _dividerWidth + _gap;
                      final paragraph =
                          textWidth(blockLabel) +
                          2 * _padding +
                          _chevronGap +
                          _chevronSize;
                      final insertLabel = textWidth(toolbar.insert);
                      final available =
                          box.maxWidth - paragraph - divider - buttonSlot;
                      final room = available - buttonSlot - _gap;
                      var toolsWidth = 0.0;
                      var visible = 0;
                      for (var i = 0; i < tools.length; i++) {
                        toolsWidth +=
                            buttonSlot + (startsGroup(i) ? divider : 0);
                        if (toolsWidth <= room) visible++;
                      }
                      final showInsertLabel = toolsWidth + insertLabel <= room;
                      final actions = onShare == null
                          ? const <Widget>[]
                          : <Widget>[
                              button(
                                tooltip: toolbar.find,
                                shortcut: primary(LogicalKeyboardKey.keyF),
                                active: findOpen,
                                onPressed: findOpen
                                    ? controller.closeSearch
                                    : controller.openSearch,
                                child: const Icon(LucideIcons.search),
                              ),
                              if (!writing && onAsk != null)
                                button(
                                  tooltip: context.l10n.diary.askAssistant,
                                  active: false,
                                  onPressed: onAsk,
                                  child: const Icon(
                                    LucideIcons.botMessageSquare,
                                  ),
                                ),
                              Builder(
                                builder: (anchor) => button(
                                  tooltip: context.l10n.diary.exportDiary,
                                  active: false,
                                  onPressed: () => onShare!(anchor),
                                  child: const Icon(LucideIcons.share),
                                ),
                              ),
                            ];
                      // Ask hides while writing; keep its slot so focus cannot flip the layout.
                      final actionSlots = onShare == null
                          ? 0
                          : onAsk == null
                          ? 2
                          : 3;
                      final compact =
                          toolsWidth +
                              insertLabel +
                              2 * buttonSlot +
                              divider +
                              actionSlots * buttonSlot +
                              (actionSlots == 0 ? 0 : _gap) >
                          available;

                      return Row(
                        spacing: _gap,
                        children: [
                          if (!compact) ...[
                            button(
                              tooltip: toolbar.undo,
                              shortcut: primary(LogicalKeyboardKey.keyZ),
                              active: false,
                              onPressed: editing && state.canUndo
                                  ? () => _exec(.undo)
                                  : null,
                              child: const Icon(LucideIcons.undo2),
                            ),
                            button(
                              tooltip: toolbar.redo,
                              shortcut: primary(
                                LogicalKeyboardKey.keyZ,
                                shift: true,
                              ),
                              active: false,
                              onPressed: editing && state.canRedo
                                  ? () => _exec(.redo)
                                  : null,
                              child: const Icon(LucideIcons.redo2),
                            ),
                            _divider,
                          ],
                          Builder(
                            builder: (anchor) => button(
                              tooltip: context.l10n.editor.paragraphStyle,
                              active: openMenu == .paragraph,
                              onPressed: editing
                                  ? () => _paragraph(anchor)
                                  : null,
                              child: Row(
                                spacing: _chevronGap,
                                children: [
                                  Text(blockLabel),
                                  const Icon(
                                    LucideIcons.chevronDown,
                                    size: _chevronSize,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          for (var i = 0; i < visible; i++) ...[
                            if (startsGroup(i)) _divider,
                            toolButton(tools[i]),
                          ],
                          _divider,
                          Builder(
                            builder: (anchor) => button(
                              tooltip: toolbar.insert,
                              active: openMenu == .insert,
                              onPressed: editing ? () => _insert(anchor) : null,
                              child: Row(
                                spacing: _padding,
                                children: [
                                  const Icon(LucideIcons.plus, size: _plusSize),
                                  if (showInsertLabel) Text(toolbar.insert),
                                ],
                              ),
                            ),
                          ),
                          if (compact || actions.isNotEmpty) const Spacer(),
                          if (compact)
                            Builder(
                              builder: (anchor) => button(
                                tooltip: context.l10n.common.more,
                                active: openMenu == .more,
                                child: const Icon(LucideIcons.ellipsis),
                                onPressed: () => _more(
                                  anchor,
                                  overflow: tools.skip(visible),
                                ),
                              ),
                            )
                          else
                            ...actions,
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _SaveStatusLabel(status: saveStatus, savedAt: sessionSavedAt),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveStatusLabel extends StatelessWidget {
  const _SaveStatusLabel({required this.status, required this.savedAt});

  final String status;
  final DateTime? savedAt;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final typography = theme.typography;
    switch (status) {
      case 'saving':
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            const MSpinner(size: MSpinner.xs),
            Text(
              context.l10n.diary.saving,
              style: typography.bodySmall.textMuted,
            ),
          ],
        );
      case 'failed':
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Icon(
              LucideIcons.triangleAlert,
              size: 13,
              color: theme.colors.status(.danger).text,
            ),
            Text(
              context.l10n.diary.unsaved,
              style: typography.bodySmall.dangerText,
            ),
          ],
        );
      default:
        final at = savedAt;
        if (at == null) return const SizedBox.shrink();
        final label = context.l10n.editor.savedAt(time: formatDesktopClock(at));
        return Text(label, style: typography.bodySmall.textMuted.tabular);
    }
  }
}

class DesktopWritingStats extends ConsumerWidget {
  const DesktopWritingStats({
    super.key,
    this.count,
    this.selected,
    this.elapsed,
    this.fallback = 0,
  });
  final ValueListenable<int?>? count;
  final ValueListenable<int>? selected;
  final ValueListenable<int>? elapsed;
  final int fallback;

  static String _formatElapsed(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref.watch(kvValueProvider(MoodiaryKVs.showWordCount));
    final time = ref.watch(kvValueProvider(MoodiaryKVs.showWritingTime));
    final style = context.theme.typography.bodySmall.textMuted.tabular;
    return ListenableBuilder(
      listenable: Listenable.merge([count, selected, elapsed]),
      builder: (context, _) {
        final total = count?.value ?? fallback;
        final selection = selected?.value ?? 0;
        final seconds = elapsed?.value ?? 0;
        final parts = [
          if (words)
            selection > 0
                ? context.l10n.diary.selectedWordCount(
                    selected: selection,
                    count: total,
                  )
                : context.l10n.diary.wordCount(count: total),
          if (time && seconds > 0) _formatElapsed(seconds),
        ];
        if (parts.isEmpty) return const SizedBox.shrink();
        return Text(
          parts.join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}
