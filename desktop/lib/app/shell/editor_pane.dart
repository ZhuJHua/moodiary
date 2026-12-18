import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/window/image_transfer.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'copy_diary_text.dart';
import 'desktop_dates.dart';
import 'file_drop.dart';
import 'navigation.dart';

class EditorPane extends ConsumerStatefulWidget {
  const EditorPane({
    super.key,
    required this.diary,
    required this.controller,
    required this.editing,
    required this.child,
    this.saveStatus = 'idle',
    this.lastSavedAt,
    this.characterCount,
    this.elapsed,
    this.incoming = 0,
    this.outgoing = 0,
    this.onNewPlace,
    this.onPickTime,
    this.onPickDate,
    this.onPickCategory,
    this.onAddTag,
    this.onChangeMood,
    this.onChangeWeather,
    this.onClearWeather,
    this.onPickPlace,
    this.onClearPosition,
  });

  factory EditorPane.fromPaneData(
    DiaryPaneData data, {
    Key? key,
    required Widget child,
  }) => EditorPane(
    key: key,
    diary: data.diary,
    controller: data.controller,
    editing: data.editing,
    saveStatus: data.saveStatus,
    lastSavedAt: data.lastSavedAt,
    characterCount: data.characterCount,
    elapsed: data.elapsed,
    incoming: data.incoming,
    outgoing: data.outgoing,
    onNewPlace: data.onNewPlace,
    onPickTime: data.onPickTime,
    onPickDate: data.onPickDate,
    onPickCategory: data.onPickCategory,
    onAddTag: data.onAddTag,
    onChangeMood: data.onChangeMood,
    onChangeWeather: data.onChangeWeather,
    onClearWeather: data.onClearWeather,
    onPickPlace: data.onPickPlace,
    onClearPosition: data.onClearPosition,
    child: child,
  );

  final Diary? diary;
  final MoodiaryEditorController controller;
  final bool editing;
  final Widget child;
  final String saveStatus;
  final DateTime? lastSavedAt;
  final ValueListenable<int?>? characterCount;
  final ValueListenable<int>? elapsed;
  final int incoming, outgoing;
  final VoidCallback? onNewPlace;
  final ValueChanged<BuildContext>? onPickTime;
  final ValueChanged<BuildContext>? onPickDate;
  final VoidCallback? onPickCategory;
  final VoidCallback? onAddTag;
  final ValueChanged<DiaryMood?>? onChangeMood;
  final ValueChanged<String>? onChangeWeather;
  final VoidCallback? onClearWeather;
  final ValueChanged<String>? onPickPlace;
  final VoidCallback? onClearPosition;

  @override
  ConsumerState<EditorPane> createState() => _EditorPaneState();
}

class _EditorPaneState extends ConsumerState<EditorPane> {
  // An overlay can take focus. Keep the toolbar and its anchor in place.
  bool? _writingBeforeInsert;

  bool _writing(EditorFocusTarget target) =>
      _writingBeforeInsert ?? target == .editor;

  void _setInsertOpen(bool open) {
    if (!mounted) return;
    setState(() {
      _writingBeforeInsert = open
          ? widget.controller.focusTarget.value == .editor
          : null;
    });
  }

  DesktopNavigation? _nav;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _nav = DesktopScope.maybeOf(context);
    _nav?.editorCommand = _command;
    _nav?.hasTextSelection = _hasTextSelection;
  }

  bool _hasTextSelection() =>
      mounted &&
      widget.controller.focusTarget.value == .editor &&
      widget.controller.state.value.textSelected;

  void _command(DiaryCommand command) {
    if (!mounted) return;
    final controller = widget.controller;
    switch (command) {
      case .search:
        if (_hasTextSelection()) unawaited(controller.editLink(context));
      case .find:
        controller.openSearch();
      case .replace:
        if (widget.editing) controller.openReplace();
      case .image:
        if (widget.editing) controller.insertItem?.call(.gallery);
      case .record:
        if (widget.editing) controller.insertItem?.call(.record);
      case .link:
        if (widget.editing) controller.insertItem?.call(.diaryLink);
      case .tags:
        widget.onAddTag?.call();
      case .metadata:
        if (MediaQuery.sizeOf(context).width < detailsBreakpoint) {
          _nav?.showDrawer(.details);
        } else {
          MoodiaryKVs.desktopMetadataVisible.set(true);
        }
      case .copy:
        unawaited(_copyText());
      case .export:
        if (widget.lastSavedAt != null) unawaited(_share(context));
    }
  }

  Future<void> _copyText() async {
    final id = widget.diary?.id;
    if (id == null) return;
    await copyDiaryText(context, id);
  }

  @override
  void initState() {
    super.initState();
    widget.controller.pasteImages = _paste;
  }

  @override
  void didUpdateWidget(EditorPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.pasteImages = null;
      widget.controller.pasteImages = _paste;
    }
  }

  @override
  void dispose() {
    if (_nav?.editorCommand == _command) {
      _nav?.editorCommand = null;
      _nav?.hasTextSelection = null;
    }
    widget.controller.pasteImages = null;
    super.dispose();
  }

  Future<bool> _paste() => pasteDesktopImage(
    insertFiles: (paths) =>
        _insert(paths.where((path) => DropKind.of(path) == .image).toList()),
    insertPng: (data) async {
      if (mounted && widget.editing) await widget.controller.insertPng(data);
    },
  );

  Future<bool> _insert(List<String> paths) async {
    var accepted = false;
    for (final path in paths) {
      if (!mounted || !widget.editing) break;
      accepted = true;
      try {
        final kind = DropKind.of(path);
        if (kind != .image) {
          final insert = widget.controller.insertFile;
          if (insert == null) {
            toast.error(message: context.l10n.editor.toolbar.insertFailed);
            continue;
          }
          await insert(switch (kind) {
            .audio => .audio,
            .video => .video,
            _ => .attachment,
          }, path);
          continue;
        }
        final name = await MediaManager.saveImage(
          XFile(path),
          decoder: ref.read(heifDecoderProvider),
        );
        if (!mounted || !widget.editing) break;
        if (name == null) {
          toast.error(message: context.l10n.editor.toolbar.insertFailed);
          continue;
        }
        await widget.controller.exec(.insertImage, {'name': name});
      } catch (error, stack) {
        logger.e('Insert file failed', error: error, stackTrace: stack);
        if (mounted) {
          toast.error(message: context.l10n.editor.toolbar.insertFailed);
        }
      }
    }
    return accepted;
  }

  Future<void> _share(BuildContext anchor) async {
    final diary = widget.diary;
    if (diary == null) return;
    await ref.read(diaryShareHandlerProvider)(anchor, diary.id);
  }

  @override
  Widget build(BuildContext context) {
    final assistantEnabled = ref.watch(
      kvValueProvider(MoodiaryKVs.assistantEnabled),
    );
    final nav = _nav;
    final narrow = MediaQuery.sizeOf(context).width < detailsBreakpoint;
    return MetadataSplit(
      metadata: _DetailsPane(
        controller: widget.controller,
        diary: widget.diary,
        editing: widget.editing,
        characterCount: widget.characterCount,
        elapsed: widget.elapsed,
        incoming: widget.incoming,
        outgoing: widget.outgoing,
        onNewPlace: widget.onNewPlace,
        onPickTime: widget.onPickTime,
        onPickDate: widget.onPickDate,
        onPickCategory: widget.onPickCategory,
        onAddTag: widget.onAddTag,
        onChangeMood: widget.onChangeMood,
        onChangeWeather: widget.onChangeWeather,
        onClearWeather: widget.onClearWeather,
        onPickPlace: widget.onPickPlace,
        onClearPosition: widget.onClearPosition,
      ),
      child: ColoredBox(
        color: context.theme.colors.background,
        child: CallbackShortcuts(
          bindings: {
            if (widget.editing)
              MKeys.primary(
                LogicalKeyboardKey.keyP,
                shift: true,
                platform: context.theme.platform,
              ): () =>
                  widget.controller.insertItem?.call(.gallery),
          },
          child: ImageDropRegion(
            accepts: (paths) =>
                widget.editing &&
                TickerMode.valuesOf(context).enabled &&
                DropKind.editorFiles(paths),
            preview: (context, position, paths) {
              final box = context.findRenderObject()! as RenderBox;
              final y = widget.controller.dropBoundary(position) ?? position.dy;
              return EditorDropPreview(
                paths: paths,
                caret: y - box.localToGlobal(Offset.zero).dy,
              );
            },
            onPosition: (position) =>
                widget.controller.dropBoundary(position, select: true),
            onFiles: _insert,
            child: Column(
              children: [
                Row(
                  children: [
                    if (nav != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 10),
                        child: MIconButton(
                          size: .sm,
                          tooltip: nav.listHidden
                              ? context.l10n.desktop.showList
                              : context.l10n.desktop.hideList,
                          icon: Icon(
                            nav.listHidden
                                ? LucideIcons.panelLeftOpen
                                : LucideIcons.panelLeftClose,
                            size: 14,
                          ),
                          onPressed: nav.toggleList,
                        ),
                      ),
                    Expanded(
                      child: ValueListenableBuilder(
                        valueListenable: widget.controller.focusTarget,
                        builder: (context, target, _) =>
                            _EditorFormattingToolbar(
                              controller: widget.controller,
                              editing: widget.editing,
                              writing: _writing(target),
                              inserting: _writingBeforeInsert != null,
                              onInsertOpen: _setInsertOpen,
                              saveStatus: widget.saveStatus,
                              lastSavedAt: widget.lastSavedAt,
                              onShare: widget.lastSavedAt == null
                                  ? null
                                  : _share,
                              onAsk:
                                  widget.lastSavedAt == null ||
                                      !assistantEnabled
                                  ? null
                                  : () {
                                      final id = widget.diary?.id;
                                      if (id != null) _nav?.askAssistant(id);
                                    },
                            ),
                      ),
                    ),
                  ],
                ),
                // No padding here: the editor insets its own scrolling content
                // (16 / 12), which lines text up with the toolbar icons.
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 752),
                      child: EditorDetailsAction(
                        onPressed:
                            narrow && nav != null && nav.drawer != .details
                            ? () => nav.showDrawer(.details)
                            : null,
                        child: SizedBox.expand(child: widget.child),
                      ),
                    ),
                  ),
                ),
                if (widget.editing)
                  ValueListenableBuilder(
                    valueListenable: widget.controller.focusTarget,
                    builder: (context, target, _) {
                      final fresh = widget.lastSavedAt == null;
                      if (!fresh && !_writing(target)) {
                        return const SizedBox.shrink();
                      }
                      if (ImageDropRegion.hoveringOf(context)) {
                        return const SizedBox(height: 32);
                      }
                      return SizedBox(
                        height: 32,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Row(
                            spacing: 8,
                            children: [
                              Flexible(
                                child: _WritingStats(
                                  count: widget.characterCount,
                                  elapsed: widget.elapsed,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  fresh
                                      ? context.l10n.desktop.draftFooter
                                      : context.l10n.desktop.writingHint,
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context
                                      .theme
                                      .typography
                                      .bodySmall
                                      .textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WritingStats extends ConsumerWidget {
  const _WritingStats({
    this.count,
    this.elapsed,
    this.inspector = false,
    this.fallback = 0,
  });
  final ValueListenable<int?>? count;
  final ValueListenable<int>? elapsed;
  final bool inspector;
  final int fallback;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref.watch(kvValueProvider(MoodiaryKVs.showWordCount));
    final time = ref.watch(kvValueProvider(MoodiaryKVs.showWritingTime));
    final style = context.theme.typography.bodySmall.textMuted.tabular;
    return ListenableBuilder(
      listenable: Listenable.merge([count, elapsed]),
      builder: (context, _) {
        final t = context.l10n;
        final minutes = (elapsed?.value ?? 0) ~/ 60;
        final parts = [
          if (words) t.diary.wordCount(count: count?.value ?? fallback),
          if (time)
            minutes == 0
                ? t.desktop.writingShort
                : t.desktop.writingMinutes(count: minutes),
        ];
        if (!inspector) {
          return Text(
            parts.join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
        }
        return Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 6,
          children: [for (final item in parts) Text(item, style: style)],
        );
      },
    );
  }
}

class _EditorFormattingToolbar extends StatelessWidget {
  const _EditorFormattingToolbar({
    required this.controller,
    required this.editing,
    required this.saveStatus,
    required this.lastSavedAt,
    required this.writing,
    required this.inserting,
    required this.onInsertOpen,
    required this.onShare,
    required this.onAsk,
  });

  final MoodiaryEditorController controller;
  final bool editing;
  final String saveStatus;
  final DateTime? lastSavedAt;
  final bool writing;
  final bool inserting;
  final ValueChanged<bool> onInsertOpen;
  final ValueChanged<BuildContext>? onShare;
  final VoidCallback? onAsk;

  Future<void> _insert(BuildContext anchor) async {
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
        .codeBlock => MKeys.primary(
          LogicalKeyboardKey.keyC,
          alt: true,
          platform: platform,
        ),
        _ => null,
      },
    );
    onInsertOpen(true);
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
      if (picked != null && anchor.mounted) controller.insertItem?.call(picked);
    } finally {
      onInsertOpen(false);
    }
  }

  Future<void> _paragraph(BuildContext anchor) async {
    final t = anchor.l10n;
    final level = await MMenu.show<int>(
      anchor,
      selected: controller.state.value.block.headingLevel ?? 0,
      entries: [
        MMenuEntry(value: 0, label: t.editor.toolbar.paragraph),
        MMenuEntry(value: 1, label: t.desktop.heading1),
        MMenuEntry(value: 2, label: t.desktop.heading2),
      ],
    );
    if (level == null || !anchor.mounted) return;
    if (level == 0) {
      _exec(.setParagraph);
    } else {
      _exec(.setHeading, {'level': level});
    }
  }

  void _exec(EditorCommand command, [Map<String, Object?>? args]) {
    unawaited(controller.exec(command, args));
  }

  Widget _divider() => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 6),
    child: SizedBox(height: 16, child: MDivider.vertical(space: 1)),
  );

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final t = context.l10n;
    final toolbar = t.editor.toolbar;
    final radius = BorderRadius.circular(MuiRadius.forHeight(26));
    final narrow = MediaQuery.sizeOf(context).width < detailsBreakpoint;

    return ExcludeFocus(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11),
              child: LayoutBuilder(
                builder: (context, box) => ListenableBuilder(
                  listenable: Listenable.merge([
                    controller.state,
                    controller.searchOpen,
                  ]),
                  builder: (context, _) {
                    final state = controller.state.value;
                    final findOpen = controller.searchOpen.value;
                    final marksEnabled = editing && !state.inCodeBlock;
                    // Next to the details pane the insert label gives way to
                    // the save status instead of scrolling out of view.
                    final compact = box.maxWidth < 600;

                    Widget button({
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
                        message: tooltip,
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
                              minWidth: 26,
                              minHeight: 26,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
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

                    Widget textMark(
                      String glyph, {
                      bool emphasized = false,
                      FontStyle? fontStyle,
                      TextDecoration? decoration,
                    }) => Builder(
                      builder: (context) {
                        final role = emphasized
                            ? typography.bodySmall.emphasized
                            : typography.bodySmall;
                        return Text(
                          glyph,
                          style: role
                              .withColor(
                                IconTheme.of(context).color ?? colors.textMuted,
                              )
                              .copyWith(
                                height: 1,
                                fontStyle: fontStyle,
                                decoration: decoration,
                              ),
                        );
                      },
                    );

                    MMenuEntry<void> command(
                      String label,
                      IconData icon,
                      EditorCommand command, {
                      bool enabled = true,
                    }) => MMenuEntry(
                      value: null,
                      label: label,
                      icon: icon,
                      enabled: enabled,
                      onSelected: () => _exec(command),
                    );

                    return Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 2,
                              children: [
                                if (writing && !narrow) ...[
                                  button(
                                    tooltip: toolbar.undo,
                                    active: false,
                                    onPressed: state.canUndo
                                        ? () => _exec(.undo)
                                        : null,
                                    child: const Icon(LucideIcons.undo2),
                                  ),
                                  button(
                                    tooltip: toolbar.redo,
                                    active: false,
                                    onPressed: state.canRedo
                                        ? () => _exec(.redo)
                                        : null,
                                    child: const Icon(LucideIcons.redo2),
                                  ),
                                  _divider(),
                                ],
                                Builder(
                                  builder: (anchor) => button(
                                    tooltip: t.desktop.paragraphStyle,
                                    active: false,
                                    onPressed: editing
                                        ? () => _paragraph(anchor)
                                        : null,
                                    child: Row(
                                      spacing: 3,
                                      children: [
                                        Text(
                                          state.block.headingLevel == null
                                              ? toolbar.paragraph
                                              : 'H${state.block.headingLevel}',
                                        ),
                                        const Icon(
                                          LucideIcons.chevronDown,
                                          size: 12,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                _divider(),
                                button(
                                  tooltip: toolbar.bold,
                                  active: state.has(.bold),
                                  onPressed: marksEnabled
                                      ? () => _exec(.toggleBold)
                                      : null,
                                  child: textMark('B', emphasized: true),
                                ),
                                button(
                                  tooltip: toolbar.italic,
                                  active: state.has(.italic),
                                  onPressed: marksEnabled
                                      ? () => _exec(.toggleItalic)
                                      : null,
                                  child: textMark(
                                    'I',
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                                if (!narrow)
                                  button(
                                    tooltip: toolbar.underline,
                                    active: state.has(.underline),
                                    onPressed: marksEnabled
                                        ? () => _exec(.toggleUnderline)
                                        : null,
                                    child: textMark(
                                      'U',
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                if (writing && !narrow) ...[
                                  button(
                                    tooltip: toolbar.strike,
                                    active: state.has(.strike),
                                    onPressed: marksEnabled
                                        ? () => _exec(.toggleStrike)
                                        : null,
                                    child: textMark(
                                      'S',
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                  button(
                                    tooltip: toolbar.highlight,
                                    active: state.has(.highlight),
                                    onPressed: marksEnabled
                                        ? () => _exec(.toggleHighlight)
                                        : null,
                                    child: const Icon(LucideIcons.highlighter),
                                  ),
                                ],
                                _divider(),
                                button(
                                  tooltip: toolbar.bulletList,
                                  active: state.list == .bullet,
                                  onPressed: editing
                                      ? () => _exec(.toggleBulletList)
                                      : null,
                                  child: const Icon(LucideIcons.list),
                                ),
                                if (!narrow)
                                  button(
                                    tooltip: toolbar.task,
                                    active: state.list == .task,
                                    onPressed: editing
                                        ? () => _exec(.toggleTaskList)
                                        : null,
                                    child: const Icon(LucideIcons.listTodo),
                                  ),
                                if (!narrow)
                                  button(
                                    tooltip: toolbar.quote,
                                    active: state.block == .blockquote,
                                    onPressed: editing
                                        ? () => _exec(.toggleBlockquote)
                                        : null,
                                    child: const Icon(LucideIcons.textQuote),
                                  ),
                                _divider(),
                                Builder(
                                  builder: (anchor) => button(
                                    tooltip: toolbar.insert,
                                    active: inserting,
                                    onPressed: editing
                                        ? () => _insert(anchor)
                                        : null,
                                    child: Row(
                                      spacing: 4,
                                      children: [
                                        const Icon(LucideIcons.plus, size: 14),
                                        if (narrow || !compact)
                                          Text(toolbar.insert),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _SaveStatusLabel(
                          status: saveStatus,
                          savedAt: lastSavedAt,
                          compact: narrow ? box.maxWidth < 430 : compact,
                        ),
                        if (narrow)
                          Builder(
                            builder: (anchor) => button(
                              tooltip: t.common.more,
                              active: false,
                              child: const Icon(LucideIcons.ellipsis),
                              onPressed: () => MMenu.show<void>(
                                anchor,
                                alignEnd: true,
                                entries: [
                                  MMenuEntry(
                                    value: null,
                                    label: toolbar.find,
                                    icon: LucideIcons.search,
                                    selected: findOpen,
                                    onSelected: findOpen
                                        ? controller.closeSearch
                                        : controller.openSearch,
                                  ),
                                  if (onAsk != null)
                                    MMenuEntry(
                                      value: null,
                                      label: t.diary.askAssistant,
                                      icon: LucideIcons.botMessageSquare,
                                      onSelected: onAsk,
                                    ),
                                  if (onShare != null)
                                    MMenuEntry(
                                      value: null,
                                      label: t.desktop.exportDiary,
                                      icon: LucideIcons.share,
                                      onSelected: () => onShare!(anchor),
                                    ),
                                  if (editing) ...[
                                    const MMenuDivider(),
                                    command(
                                      toolbar.undo,
                                      LucideIcons.undo2,
                                      .undo,
                                      enabled: state.canUndo,
                                    ),
                                    command(
                                      toolbar.redo,
                                      LucideIcons.redo2,
                                      .redo,
                                      enabled: state.canRedo,
                                    ),
                                    command(
                                      toolbar.underline,
                                      LucideIcons.underline,
                                      .toggleUnderline,
                                      enabled: marksEnabled,
                                    ),
                                    command(
                                      toolbar.strike,
                                      LucideIcons.strikethrough,
                                      .toggleStrike,
                                      enabled: marksEnabled,
                                    ),
                                    command(
                                      toolbar.highlight,
                                      LucideIcons.highlighter,
                                      .toggleHighlight,
                                      enabled: marksEnabled,
                                    ),
                                    command(
                                      toolbar.task,
                                      LucideIcons.listTodo,
                                      .toggleTaskList,
                                    ),
                                    command(
                                      toolbar.quote,
                                      LucideIcons.textQuote,
                                      .toggleBlockquote,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )
                        else if (onShare != null) ...[
                          button(
                            tooltip: toolbar.find,
                            active: findOpen,
                            onPressed: findOpen
                                ? controller.closeSearch
                                : controller.openSearch,
                            child: const Icon(LucideIcons.search),
                          ),
                          if (!writing && onAsk != null)
                            button(
                              tooltip: t.diary.askAssistant,
                              active: false,
                              onPressed: onAsk,
                              child: const Icon(LucideIcons.botMessageSquare),
                            ),
                          Builder(
                            builder: (anchor) => button(
                              tooltip: t.desktop.exportDiary,
                              active: false,
                              onPressed: () => onShare!(anchor),
                              child: const Icon(LucideIcons.share),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SaveStatusLabel extends StatelessWidget {
  const _SaveStatusLabel({
    required this.status,
    required this.savedAt,
    this.compact = false,
  });

  final String status;
  final DateTime? savedAt;

  /// Shows a saved state as a check with the time in its tooltip.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final typography = context.theme.typography;
    switch (status) {
      case 'saving':
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            const MSpinner(size: MSpinner.xs),
            Text(t.diary.saving, style: typography.bodySmall.textMuted),
          ],
        );
      case 'failed':
        return Text(t.diary.unsaved, style: typography.bodySmall.dangerText);
      default:
        final at = savedAt;
        final label = at == null
            ? t.diary.autoSaved
            : t.desktop.savedAt(time: formatDesktopClock(at));
        if (compact) {
          return MTooltip(
            message: label,
            child: Icon(
              LucideIcons.circleCheck,
              size: 14,
              color: context.theme.colors.textMuted,
            ),
          );
        }
        return Text(label, style: typography.bodySmall.textMuted.tabular);
    }
  }
}

class MetadataSplit extends ConsumerWidget {
  const MetadataSplit({super.key, required this.child, required this.metadata});
  final Widget child, metadata;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const visible = MoodiaryKVs.desktopMetadataVisible;
    const stored = MoodiaryKVs.desktopMetadataWidth;
    final show = ref.watch(kvValueProvider(visible));
    final preferred = ref.watch(kvValueProvider(stored));
    final nav = DesktopScope.maybeOf(context);
    final overlay = MediaQuery.sizeOf(context).width < detailsBreakpoint;
    return MDockedPane(
      side: MDockedPaneSide.end,
      width: overlay ? 268 : preferred,
      overlayOnly: overlay,
      onOverlayDismiss: overlay ? () => nav?.showDrawer(null) : null,
      defaultWidth: MDockedPane.defaultPaneWidth,
      collapsed: overlay ? nav?.drawer != .details : !show,
      resizable: true,
      semanticLabel: context.l10n.desktop.detailsPane,
      onWidthChanged: stored.set,
      pane: Stack(
        fit: StackFit.expand,
        children: [
          metadata,
          if (overlay)
            PositionedDirectional(
              end: 10,
              top: 10,
              child: MIconButton(
                size: .sm,
                tooltip: context.l10n.common.close,
                icon: const Icon(LucideIcons.x, size: 14),
                onPressed: () => nav?.showDrawer(null),
              ),
            ),
        ],
      ),
      child: child,
    );
  }
}

typedef _AttachmentEntry = ({String kind, String name});

class DesktopCategoryMark extends StatelessWidget {
  const DesktopCategoryMark(this.category, {super.key, this.size = 8});
  final Category category;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: categoryColorOf(id: category.id, colorValue: category.color),
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

class _DetailsPane extends ConsumerWidget {
  final MoodiaryEditorController controller;
  const _DetailsPane({
    required this.controller,
    required this.diary,
    required this.editing,
    this.characterCount,
    this.elapsed,
    this.incoming = 0,
    this.outgoing = 0,
    this.onNewPlace,
    this.onPickTime,
    this.onPickDate,
    this.onPickCategory,
    this.onAddTag,
    this.onChangeMood,
    this.onChangeWeather,
    this.onClearWeather,
    this.onPickPlace,
    this.onClearPosition,
  });

  final Diary? diary;
  final bool editing;
  final ValueListenable<int?>? characterCount;
  final ValueListenable<int>? elapsed;
  final int incoming, outgoing;
  final VoidCallback? onNewPlace;
  final ValueChanged<BuildContext>? onPickTime;
  final ValueChanged<BuildContext>? onPickDate;
  final VoidCallback? onPickCategory;
  final VoidCallback? onAddTag;
  final ValueChanged<DiaryMood?>? onChangeMood;
  final ValueChanged<String>? onChangeWeather;
  final VoidCallback? onClearWeather;
  final ValueChanged<String>? onPickPlace;
  final VoidCallback? onClearPosition;

  Future<void> _pickWeather(BuildContext anchor, Diary d) async {
    final t = anchor.l10n;
    const clearValue = '__clear__';
    final picked = await MMenu.show<String>(
      anchor,
      alignEnd: true,
      selected: d.weather?.icon,
      entries: [
        for (final weather in ManualWeather.values)
          MMenuEntry<String>(value: weather.code, label: weather.label(anchor)),
        if (d.weather != null) ...[
          const MMenuDivider(),
          MMenuEntry<String>(value: clearValue, label: t.diary.weatherClear),
        ],
      ],
    );
    if (picked == clearValue) {
      onClearWeather?.call();
    } else if (picked != null) {
      onChangeWeather?.call(picked);
    }
  }

  Future<void> _pickPlace(
    BuildContext anchor,
    Diary d,
    List<Place> places,
  ) async {
    final t = anchor.l10n;
    const clearValue = '__clear__';
    const createValue = '__new__';
    final picked = await MMenu.show<String>(
      anchor,
      alignEnd: true,
      selected: d.placeId,
      entries: [
        for (final place in places)
          MMenuEntry<String>(value: place.id, label: place.name),
        if (onNewPlace != null)
          MMenuEntry(value: createValue, label: t.desktop.addPlace),
        if (d.placeId != null) ...[
          const MMenuDivider(),
          MMenuEntry<String>(value: clearValue, label: t.diary.positionClear),
        ],
      ],
    );
    if (picked == clearValue) {
      onClearPosition?.call();
    } else if (picked == createValue) {
      onNewPlace?.call();
    } else if (picked != null) {
      onPickPlace?.call(picked);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = diary;
    if (d == null) return const SizedBox.shrink();
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final references = ref.watch(
      diaryMetaReferencesProvider(categoryId: d.categoryId, placeId: d.placeId),
    );
    final tagsMap = ref.watch(tagsByIdProvider).value ?? const <String, Tag>{};
    final tags = resolveTagNames(d.tagIds, tagsMap);
    final attachments = <_AttachmentEntry>[
      for (final name in d.imageName) (kind: 'image', name: name),
      for (final name in d.videoName) (kind: 'video', name: name),
      for (final name in d.audioName) (kind: 'audio', name: name),
      for (final name in d.fileName) (kind: 'file', name: name),
    ];

    Widget row({
      required String label,
      required Widget value,
      void Function(BuildContext anchor)? onTap,
    }) {
      final interactive = editing && onTap != null;
      return Builder(
        builder: (anchor) => MInkWell(
          enabled: interactive,
          onTap: interactive ? () => onTap(anchor) : null,
          borderRadius: BorderRadius.circular(MuiRadius.forHeight(32)),
          backgroundColor: MColors.transparent,
          hoverColor: colors.fill,
          pressedColor: colors.fillHover,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 40,
                    child: Text(label, style: typography.bodySmall.textMuted),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: value),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget unset(String text) =>
        Text(text, style: typography.bodyMedium.textMuted);
    const line = Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: MListDivider(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                t.desktop.detailsTitle,
                style: typography.bodyMedium.emphasized.text,
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MoodRow(
                  mood: d.mood,
                  onChanged: editing ? onChangeMood : null,
                ),
                line,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    row(
                      label: t.editor.meta.weather,
                      onTap: onChangeWeather == null
                          ? null
                          : (a) => unawaited(_pickWeather(a, d)),
                      value: d.weather == null
                          ? unset(t.desktop.pickWeather)
                          : Row(
                              spacing: 6,
                              children: [
                                Icon(
                                  qweatherIcon(d.weather!.icon),
                                  size: 14,
                                  color: colors.textMuted,
                                ),
                                Flexible(
                                  child: Text(
                                    d.weather!.temp?.isNotEmpty == true
                                        ? '${d.weather!.displayText}C'
                                        : d.weather!.text,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: typography.bodyMedium.text.tabular,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    row(
                      label: t.diary.mapPlaces,
                      onTap:
                          onPickPlace == null ||
                              (references.places.isEmpty &&
                                  d.placeId == null &&
                                  onNewPlace == null)
                          ? null
                          : (a) =>
                                unawaited(_pickPlace(a, d, references.places)),
                      value: references.place == null
                          ? unset(t.desktop.addPlace)
                          : Text(
                              references.place!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: typography.bodyMedium.text,
                            ),
                    ),
                    row(
                      label: t.common.category,
                      onTap: onPickCategory == null
                          ? null
                          : (_) => onPickCategory!(),
                      value: references.category == null
                          ? unset(t.editor.noCategory)
                          : Row(
                              spacing: 6,
                              children: [
                                DesktopCategoryMark(references.category!),
                                Flexible(
                                  child: Text(
                                    references.category!.categoryName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: typography.bodyMedium.text,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    row(
                      label: t.diary.tags,
                      onTap: onAddTag == null ? null : (_) => onAddTag!(),
                      value: tags.isEmpty
                          ? unset(t.editor.meta.addTag)
                          : Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                for (final tag in tags)
                                  MTag(label: '#${tag.name}'),
                              ],
                            ),
                    ),
                    row(
                      label: t.desktop.dateLabel,
                      onTap: onPickDate,
                      value: Row(
                        children: [
                          Expanded(
                            child: Text(
                              formatDesktopDateTime(context, d.time),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: typography.bodyMedium.text.tabular,
                            ),
                          ),
                          if (editing && onPickTime != null)
                            Builder(
                              builder: (anchor) => MIconButton(
                                diameter: 22,
                                icon: const Icon(LucideIcons.clock, size: 14),
                                tooltip: t.diary.graphColorByTime,
                                onPressed: () => onPickTime!(anchor),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                line,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.editor.toolbar.attachment,
                              style: typography.bodySmall.textMuted,
                            ),
                          ),
                          Text(
                            '${attachments.length}',
                            style: typography.bodySmall.textMuted.tabular,
                          ),
                        ],
                      ),
                    ),
                    if (attachments.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          t.desktop.attachmentHint,
                          style: typography.bodySmall.textMuted,
                        ),
                      ),
                    if (attachments.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: _AttachmentGrid(
                          controller: controller,
                          attachments: attachments,
                          allImages: d.imageName,
                        ),
                      ),
                  ],
                ),
                if (incoming + outgoing > 0) ...[
                  line,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                t.desktop.related,
                                style: typography.bodySmall.textMuted,
                              ),
                            ),
                            MButton(
                              size: .sm,
                              variant: .plain,
                              label: t.diary.graphLocal,
                              onPressed: () =>
                                  DesktopScope.of(context).showGraph(d.id),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 16,
                          children: [
                            for (final (icon, text) in [
                              (
                                LucideIcons.arrowUpRight,
                                '$outgoing ${t.diary.graphOutgoing}',
                              ),
                              (
                                LucideIcons.cornerDownLeft,
                                '$incoming ${t.diary.graphIncoming}',
                              ),
                            ])
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 4,
                                children: [
                                  Icon(icon, size: 14, color: colors.textMuted),
                                  Text(
                                    text,
                                    style:
                                        typography.bodySmall.textMuted.tabular,
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const MListDivider(indent: 16),
        Padding(
          padding: const EdgeInsets.all(16),
          child: _WritingStats(
            inspector: true,
            count: characterCount,
            elapsed: elapsed,
            fallback: d.contentText.replaceAll(RegExp(r'\s+'), '').length,
          ),
        ),
      ],
    );
  }
}

class _MoodRow extends StatefulWidget {
  const _MoodRow({required this.mood, required this.onChanged});
  final DiaryMood? mood;
  final ValueChanged<DiaryMood?>? onChanged;
  @override
  State<_MoodRow> createState() => _MoodRowState();
}

class _MoodRowState extends State<_MoodRow> {
  bool open = false;
  Future<void> _pick() async {
    setState(() => open = true);
    final result = await MPopover.show<({DiaryMood? mood})>(
      context,
      anchor: .widget(context),
      side: true,
      builder: (context) {
        final theme = context.theme;
        final colors = theme.colors;
        return SizedBox(
          width: 296,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  spacing: 2,
                  children: [
                    for (final mood in DiaryMood.values)
                      Expanded(
                        child: Semantics(
                          selected: widget.mood == mood,
                          child: MInkWell(
                            borderRadius: BorderRadius.circular(
                              MuiRadius.forHeight(32),
                            ),
                            onTap: () => Navigator.pop(context, (mood: mood)),
                            backgroundColor: mood == widget.mood
                                ? colors.selected
                                : MColors.transparent,
                            hoverColor: colors.fillHover,
                            pressedColor: colors.fillPressed,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                spacing: 5,
                                children: [
                                  MoodGlyph(mood: mood, size: 24),
                                  Text(
                                    mood.label(context),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.typography.bodySmall.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (widget.mood != null) ...[
                  const MDivider(),
                  MButton(
                    variant: .plain,
                    label: context.l10n.desktop.clearMood,
                    onPressed: () => Navigator.pop(context, (mood: null)),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() => open = false);
    if (result != null) widget.onChanged?.call(result.mood);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    return MInkWell(
      onTap: widget.onChanged == null ? null : _pick,
      borderRadius: theme.containerBorderRadius(.group),
      backgroundColor: open ? colors.selected : MColors.transparent,
      hoverColor: colors.fill,
      pressedColor: colors.fillHover,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          spacing: 12,
          children: [
            MoodGlyph(mood: widget.mood, size: 28),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.editor.meta.mood,
                    style: theme.typography.bodySmall.textMuted,
                  ),
                  Text(
                    widget.mood?.label(context) ??
                        context.l10n.common.moodUnset,
                    style: theme.typography.bodyMedium.emphasized.text,
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.chevronDown, size: 14, color: colors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _AttachmentGrid extends StatelessWidget {
  final MoodiaryEditorController controller;
  const _AttachmentGrid({
    required this.controller,
    required this.attachments,
    required this.allImages,
  });

  final List<_AttachmentEntry> attachments;
  final List<String> allImages;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final radius = context.theme.containerBorderRadius(.group);

    return GridView.builder(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: attachments.length,
      itemBuilder: (context, index) {
        final item = attachments[index];
        VoidCallback? onTap;
        Widget content;
        switch (item.kind) {
          case 'image':
            final path = AppFiles.getRealPath('image', item.name);
            final imageIndex = allImages.indexOf(item.name);
            onTap = () {
              final resolved = [
                for (final name in allImages)
                  AppFiles.getRealPath('image', name),
              ];
              unawaited(
                MImageBrowser.show(
                  context,
                  images: resolved,
                  initialIndex: imageIndex < 0 ? 0 : imageIndex,
                ),
              );
            };
            content = Image.file(
              File(path),
              fit: BoxFit.cover,
              cacheWidth: 160,
              errorBuilder: (_, _, _) =>
                  Icon(LucideIcons.image, size: 16, color: colors.textMuted),
            );
          case 'video':
            final thumb = AppFiles.getRealPath('thumbnail', item.name);
            onTap = () => unawaited(
              MVideoPlayerPage.showByName(context, name: item.name),
            );
            content = Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  File(thumb),
                  fit: BoxFit.cover,
                  cacheWidth: 160,
                  errorBuilder: (_, _, _) => Icon(
                    LucideIcons.video,
                    size: 16,
                    color: colors.textMuted,
                  ),
                ),
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: Icon(
                    LucideIcons.video,
                    size: 12,
                    color: colors.onMedia,
                  ),
                ),
              ],
            );
          case 'audio':
            onTap = () => controller.scrollToAudio(item.name);
            content = ValueListenableBuilder(
              valueListenable: controller.audioDurations,
              builder: (context, durations, _) {
                final duration = durations[item.name];
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 4,
                  children: [
                    Icon(LucideIcons.mic, size: 16, color: colors.textMuted),
                    if (duration != null)
                      Text(
                        '${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}',
                        style: context
                            .theme
                            .typography
                            .bodySmall
                            .textMuted
                            .tabular,
                      ),
                  ],
                );
              },
            );
          default:
            onTap = () => unawaited(AttachmentLauncher.open(item.name));
            content = Icon(
              LucideIcons.fileText,
              size: 16,
              color: colors.textMuted,
            );
        }

        return MInkWell(
          onTap: onTap,
          borderRadius: radius,
          backgroundColor: colors.fillSubtle,
          hoverColor: colors.fill,
          pressedColor: colors.fillPressed,
          child: MClip(
            borderRadius: radius,
            child: SizedBox.expand(child: content),
          ),
        );
      },
    );
  }
}
