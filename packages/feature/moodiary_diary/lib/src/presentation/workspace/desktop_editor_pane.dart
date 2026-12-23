import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../detail/diary_metadata_pickers.dart';

part 'desktop_editor_details.dart';

final _whitespacePattern = RegExp(r'\s+');

int _nonWhitespaceCount(String? text) =>
    text?.replaceAll(_whitespacePattern, '').length ?? 0;

class DesktopEditorPane extends ConsumerStatefulWidget {
  const DesktopEditorPane({
    super.key,
    required this.session,
    required this.metadata,
    required this.characterCount,
    required this.links,
    required this.qweatherReady,
    this.onAddTag,
    required this.child,
  });
  final DiaryEditSession session;
  final DiaryMetadataController metadata;
  final ValueListenable<int?> characterCount;
  final ValueListenable<({int incoming, int outgoing})> links;
  final bool qweatherReady;
  final VoidCallback? onAddTag;
  final Widget child;
  Diary? get diary => session.diary;
  MoodiaryEditorController get controller => session.editor;
  bool get editing =>
      session.editing &&
      (diary == null || DiaryType.fromValue(diary!.type).isEditable);
  @override
  ConsumerState<DesktopEditorPane> createState() => _DesktopEditorPaneState();
}

class _DesktopEditorPaneState extends ConsumerState<DesktopEditorPane> {
  // An overlay can take focus. Keep the toolbar and its anchor in place.
  bool? _writingBeforeMenu;
  DesktopToolbarMenu? _openMenu;

  bool _writing(EditorFocusTarget target) =>
      _writingBeforeMenu ?? target == .editor;

  void _setMenuOpen(DesktopToolbarMenu? menu) {
    if (!mounted) return;
    setState(() {
      _openMenu = menu;
      _writingBeforeMenu = menu != null
          ? (_writingBeforeMenu ??
                widget.controller.focusTarget.value == .editor)
          : null;
    });
  }

  DesktopDiaryWorkspaceHost? _nav;
  VoidCallback? _unregister;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host = DesktopDiaryHostScope.watch(context);
    if (identical(host, _nav)) return;
    _unregister?.call();
    _nav = host;
    _unregister = host?.editor.register((
      execute: _command,
      hasTextSelection: _hasTextSelection,
    ));
  }

  bool _hasTextSelection() {
    if (!mounted ||
        !widget.editing ||
        widget.controller.focusTarget.value != .editor) {
      return false;
    }
    final state = widget.controller.state.value;
    return state.textSelected && !state.inCodeBlock && !state.has(.code);
  }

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
        if (widget.session.lastSavedAt != null) unawaited(_share(context));
    }
  }

  Future<void> _copyText() async {
    final id = widget.diary?.id;
    if (id == null) return;
    await copyDiaryText(context, ref, id);
  }

  @override
  void dispose() {
    _unregister?.call();
    super.dispose();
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
    final toolbarTools = DesktopToolbarPrefs.decode(
      ref.watch(kvValueProvider(MoodiaryKVs.desktopEditorToolbar)),
    );
    final nav = _nav;
    final narrow = MediaQuery.sizeOf(context).width < detailsBreakpoint;
    return DesktopMetadataSplit(
      metadata: ValueListenableBuilder(
        valueListenable: widget.links,
        builder: (context, links, _) => _DetailsPane(
          metadata: widget.metadata,
          diary: widget.diary,
          editing: widget.editing,
          characterCount: widget.characterCount,
          incoming: links.incoming,
          outgoing: links.outgoing,
          onAddTag: widget.onAddTag,
          qweatherReady: widget.qweatherReady,
        ),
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
          child: FileDropRegion(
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
            onFiles: (paths) => insertDesktopFiles(
              context,
              ref,
              widget.controller,
              paths,
              () => widget.editing,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    if (nav != null && nav.listHidden && nav.canToggleDiaryList)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 10),
                        child: MIconButton(
                          size: .sm,
                          foregroundColor: context.theme.colors.textMuted,
                          tooltip: context.l10n.diary.showList,
                          shortcut: MKeys.primary(
                            LogicalKeyboardKey.backslash,
                            platform: context.theme.platform,
                          ),
                          icon: const Icon(LucideIcons.panelLeftOpen, size: 16),
                          onPressed: nav.toggleList,
                        ),
                      ),
                    Expanded(
                      child: ValueListenableBuilder(
                        valueListenable: widget.controller.focusTarget,
                        builder: (context, target, _) => DesktopEditorToolbar(
                          controller: widget.controller,
                          tools: toolbarTools,
                          editing: widget.editing,
                          writing: _writing(target),
                          openMenu: _openMenu,
                          onMenuOpen: _setMenuOpen,
                          saveStatus: widget.session.saveStatus.name,
                          sessionSavedAt: widget.session.sessionSavedAt,
                          onCustomizeToolbar: nav == null
                              ? null
                              : () => nav.settings(
                                  EditorToolbarSettingRoute.path,
                                ),
                          onShare: widget.session.lastSavedAt == null
                              ? null
                              : _share,
                          onAsk:
                              widget.session.lastSavedAt == null ||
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
                // No padding: the editor insets its own content.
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
                      final showWords = ref.watch(
                        kvValueProvider(MoodiaryKVs.showWordCount),
                      );
                      final showTime = ref.watch(
                        kvValueProvider(MoodiaryKVs.showWritingTime),
                      );
                      if ((!showWords && !showTime) || !_writing(target)) {
                        return const SizedBox.shrink();
                      }
                      if (FileDropRegion.hoveringOf(context)) {
                        return const SizedBox(height: 32);
                      }
                      return SizedBox(
                        height: 32,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: DesktopWritingStats(
                              count: widget.characterCount,
                              elapsed: widget.session.elapsed,
                              fallback: _nonWhitespaceCount(
                                widget.diary?.contentText,
                              ),
                            ),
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

class DesktopMetadataSplit extends ConsumerWidget {
  const DesktopMetadataSplit({
    super.key,
    required this.child,
    required this.metadata,
  });
  final Widget child, metadata;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const visible = MoodiaryKVs.desktopMetadataVisible;
    const stored = MoodiaryKVs.desktopMetadataWidth;
    final show = ref.watch(kvValueProvider(visible));
    final preferred = ref.watch(kvValueProvider(stored));
    final nav = DesktopDiaryHostScope.watch(context);
    final overlay = MediaQuery.sizeOf(context).width < detailsBreakpoint;
    return MDockedPane(
      side: MDockedPaneSide.end,
      width: overlay ? 268 : preferred,
      overlayOnly: overlay,
      onOverlayDismiss: overlay ? () => nav?.showDrawer(null) : null,
      defaultWidth: MDockedPane.defaultPaneWidth,
      collapsed: overlay ? nav?.drawer != .details : !show,
      resizable: true,
      semanticLabel: context.l10n.common.detailsPane,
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
