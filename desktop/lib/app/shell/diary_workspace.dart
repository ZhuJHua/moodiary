import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/shell/copy_diary_text.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart'
    show editControllerProvider;
import 'package:moodiary_export/moodiary_export.dart' show showDiaryShareSheet;
import 'package:moodiary_files/moodiary_files.dart' show filePickerProvider;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'desktop_dates.dart';
import 'editor_pane.dart';
import 'navigation.dart';

class DiaryListRow {
  const DiaryListRow({
    required this.id,
    required this.title,
    required this.time,
    this.excerpt = '',
    this.mood,
    this.weatherIcon,
    this.weatherText,
    this.placeName,
    this.imageCount = 0,
    this.videoCount = 0,
    this.audioCount = 0,
    this.fileCount = 0,
  });

  final String id;
  final String title;
  final String excerpt;
  final DateTime time;
  final DiaryMood? mood;
  final String? weatherIcon;
  final String? weatherText;
  final String? placeName;
  final int imageCount;
  final int videoCount;
  final int audioCount;
  final int fileCount;
}

class DiaryWorkspace extends ConsumerStatefulWidget {
  const DiaryWorkspace({
    super.key,
    required this.query,
    required this.newDiary,
  });

  final String query;
  final int newDiary;

  @override
  ConsumerState<DiaryWorkspace> createState() => _DiaryWorkspaceState();
}

class _DiaryWorkspaceState extends ConsumerState<DiaryWorkspace> {
  Timer? debounce;
  final search = diarySearchControllerProvider;
  final draftProvider = editControllerProvider(null, defaultType: .tiptap);
  bool _hasSelection = false;
  bool? _reportedEmpty;

  @override
  void initState() {
    super.initState();
    if (widget.query.isNotEmpty) _search();
  }

  @override
  void didUpdateWidget(DiaryWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) _search();
  }

  void _search() {
    debounce?.cancel();
    if (widget.query.isEmpty) return;
    debounce = Timer(
      const Duration(milliseconds: 250),
      () => ref.read(search.notifier).search(widget.query),
    );
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  void _syncNavEmpty(bool empty) {
    if (_reportedEmpty == empty) return;
    _reportedEmpty = empty;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      DesktopScope.maybeOf(context)?.setDiariesEmpty(empty);
    });
  }

  void _onSelectionChanged(bool selected) {
    _hasSelection = selected;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      DesktopScope.maybeOf(context)?.setHasSelectedDiary(selected);
    });
  }

  Future<bool> _delete(DiaryControllerProvider provider, String id) async {
    final repo = ref.read(diaryRepositoryProvider);
    final overlay = Navigator.of(context).overlay!.context;
    final undo = context.l10n.common.undo;
    final moved = await ref.read(provider.notifier).softDeleteByIds({id});
    if (!mounted || !overlay.mounted) return false;
    showRecycleResult(overlay, repo, moved, 1, undo);
    if (widget.query.isNotEmpty) {
      unawaited(ref.read(search.notifier).search(widget.query));
    }
    return moved.isNotEmpty;
  }

  Future<void> _restoreBackup() async {
    final t = context.l10n;
    final file = await ref
        .read(filePickerProvider)
        .pickFile(allowedExtensions: ['zip']);
    if (file == null || !mounted) return;

    final confirmed = await MAlert.confirm(
      context,
      title: t.export.restoreFromBackup,
      message: t.export.restoreConfirmMessage,
      confirmLabel: t.export.restoreConfirmLabel,
    );
    if (!confirmed || !mounted) return;

    final task = MBlockingTask.run(context, label: t.export.restoring);
    try {
      final BackupImportResult result;
      try {
        result = await ref.read(backupArchiveProvider).import(file.path);
      } finally {
        await task.done();
      }
      final base = t.export.restoreSummary(
        diary: result.diaryCount,
        category: result.categoryCount,
        tag: result.tagCount,
        media: result.mediaCount,
      );
      final withSkipped = result.skipped > 0
          ? t.export.restoreSummarySkipped(base: base, skipped: result.skipped)
          : base;
      final summary = result.failed > 0
          ? t.export.restoreSummaryFailed(
              base: withSkipped,
              failed: result.failed,
            )
          : withSkipped;
      if (result.cancelled) {
        toast.error(message: t.export.restoreStopped(summary: summary));
      } else if (result.failed > 0) {
        toast.error(message: t.export.restorePartial(summary: summary));
      } else {
        toast.success(message: t.export.restoreDone(summary: summary));
      }
    } catch (error) {
      toast.error(message: t.export.restoreFailed(error: '$error'));
    }
  }

  Future<void> _openSortFilterMenu(BuildContext anchor) async {
    var sort = MoodiaryKVs.homeSortMode.get() ?? DiarySort.timeDesc.number;
    var filter = ref.read(homeDiaryFilterProvider);
    final categories = ref.read(orderedCategoriesProvider).value ?? const [];

    String sortLabel(BuildContext ctx, DiarySort value) => switch (value) {
      .timeDesc => ctx.l10n.diary.sortNewestFirst,
      .timeAsc => ctx.l10n.diary.sortOldestFirst,
      .lastModifiedDesc => ctx.l10n.diary.sortModifiedFirst,
    };

    await MMenu.showBuilder<void>(
      anchor,
      alignEnd: true,
      builder: (menuContext, rebuild) {
        final l10n = menuContext.l10n;
        return [
          MMenuHeader(l10n.diary.sortTitle),
          for (final item in DiarySort.values)
            MMenuEntry<void>(
              value: null,
              label: sortLabel(menuContext, item),
              selected: sort == item.number,
              closeOnSelect: false,
              onSelected: () {
                if (sort == item.number) return;
                sort = item.number;
                MoodiaryKVs.homeSortMode.set(sort);
                rebuild();
              },
            ),
          const MMenuDivider(),
          MMenuHeader(l10n.common.category),
          MMenuEntry<void>(
            value: null,
            label: l10n.diary.categoryAllDiary,
            selected: filter.isAll,
            closeOnSelect: false,
            onSelected: () {
              if (filter.isAll) return;
              filter = const DiaryFilter.all();
              ref.read(homeDiaryFilterProvider.notifier).select(filter);
              rebuild();
            },
          ),
          for (final category in categories)
            MMenuEntry<void>(
              value: null,
              label: category.categoryName,
              selected: filter.categoryId == category.id,
              closeOnSelect: false,
              onSelected: () {
                final next = DiaryFilter.category(category.id);
                if (filter == next) return;
                filter = next;
                ref.read(homeDiaryFilterProvider.notifier).select(filter);
                rebuild();
              },
            ),
          MMenuEntry<void>(
            value: null,
            label: l10n.diary.categoryNoCategory,
            selected: filter.uncategorized,
            closeOnSelect: false,
            onSelected: () {
              const next = DiaryFilter.uncategorized();
              if (filter == next) return;
              filter = next;
              ref.read(homeDiaryFilterProvider.notifier).select(filter);
              rebuild();
            },
          ),
        ];
      },
    );
  }

  static (String title, String excerpt) _splitText(
    String heading,
    String preview,
  ) {
    if (heading.trim().isNotEmpty) {
      return (heading.trim(), preview.trim().replaceAll('\n', ' '));
    }
    final lines = preview
        .trim()
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) return ('', '');
    return (lines.first, lines.skip(1).join(' '));
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(homeDiaryFilterProvider);
    final provider = diaryControllerProvider(
      categoryId: filter.categoryId,
      uncategorized: filter.uncategorized,
      tagName: filter.tagName,
    );
    final page = ref.watch(provider);
    final results = widget.query.isEmpty ? null : ref.watch(search);
    final places = ref.watch(placeMapProvider);
    final stats = ref.watch(dashboardControllerProvider).value;
    final categoryCounts = ref.watch(categoryDiaryCountsProvider).value;

    final rows = <DiaryListRow>[
      if (results == null)
        for (final diary in page.value?.items ?? const <DiarySummary>[]) ...[
          (() {
            final (title, excerpt) = _splitText(
              diary.heading,
              diary.contentPreview,
            );
            final videos = diary.visualMedia.where((m) => m.isVideo).length;
            final images =
                diary.visualMedia.where((m) => !m.isVideo).length +
                diary.moreVisualCount;
            return DiaryListRow(
              id: diary.id,
              title: title,
              excerpt: excerpt,
              time: diary.time.toLocal(),
              mood: diary.mood,
              weatherIcon: diary.weatherIcon,
              placeName: diary.placeId == null
                  ? null
                  : places[diary.placeId]?.name,
              imageCount: images,
              videoCount: videos,
              audioCount: diary.audioCount,
              fileCount: diary.fileCount,
            );
          })(),
        ]
      else if (results.query == widget.query)
        for (final hit in results.results) ...[
          (() {
            final (title, excerpt) = _splitText('', hit.diary.contentText);
            return DiaryListRow(
              id: hit.diary.id,
              title: title,
              excerpt: excerpt,
              time: hit.diary.time.toLocal(),
              mood: hit.diary.mood,
              weatherIcon: hit.diary.weather?.icon,
              weatherText: hit.diary.weather?.text,
              placeName: hit.diary.placeId == null
                  ? null
                  : places[hit.diary.placeId]?.name,
              imageCount: hit.diary.imageName.length,
              videoCount: hit.diary.videoName.length,
              audioCount: hit.diary.audioName.length,
              fileCount: hit.diary.fileName.length,
            );
          })(),
        ],
    ];

    final isFirstUseEmpty =
        widget.query.isEmpty &&
        filter.isAll &&
        !page.isLoading &&
        !page.hasError &&
        rows.isEmpty;
    _syncNavEmpty(isFirstUseEmpty && !_hasSelection);

    final totalCount = results != null
        ? results.totalCount
        : filter.isAll
        ? (categoryCounts?.total ?? rows.length)
        : filter.categoryId != null
        ? (categoryCounts?.byCategory[filter.categoryId!] ?? rows.length)
        : rows.length;

    final now = DateTime.now();
    final todayKey = DateTime(now.year, now.month, now.day);
    final todayCount =
        stats?.byDay[todayKey]?.count ??
        rows
            .where(
              (r) =>
                  r.time.year == now.year &&
                  r.time.month == now.month &&
                  r.time.day == now.day,
            )
            .length;
    final thisMonthCount =
        stats?.thisMonthCount ??
        rows
            .where((r) => r.time.year == now.year && r.time.month == now.month)
            .length;
    final streakDays = stats?.streakDays ?? 0;

    return DiaryPanes(
      rows: rows,
      totalCount: totalCount,
      query: widget.query,
      filterActive: !filter.isAll,
      isFirstUseEmpty: isFirstUseEmpty,
      todayCount: todayCount,
      thisMonthCount: thisMonthCount,
      streakDays: streakDays,
      draftId: () => ref.read(draftProvider).value?.id,
      resetDraft: () => ref.invalidate(draftProvider),
      newDiary: widget.newDiary,
      loading: results == null
          ? page.isLoading
          : results.query != widget.query || results.isSearching,
      empty: results != null
          ? context.l10n.diary.searchNoResult
          : page.hasError
          ? context.l10n.common.loadFailed
          : context.l10n.diary.tabViewEmpty,
      more: results?.hasMore ?? page.value?.hasMore ?? false,
      loadMore: () {
        if (results != null) {
          unawaited(ref.read(search.notifier).loadMore());
        } else {
          unawaited(ref.read(provider.notifier).loadMore());
        }
      },
      flush: ref.read(openDiaryRegistryProvider).flushPendingEdits,
      delete: (id) => _delete(provider, id),
      onSelectionChanged: _onSelectionChanged,
      onOpenSortFilter: _openSortFilterMenu,
      onCopyText: (id) => unawaited(copyDiaryText(context, id)),
      onExportDiary: (anchor, id) => unawaited(showDiaryShareSheet(anchor, id)),
      onSyncCloud: () =>
          DesktopScope.maybeOf(context)?.settings(BackupSyncRoute.path),
      onLanReceive: () => unawaited(const LanReceiveRoute().push(context)),
      onRestoreBackup: () => unawaited(_restoreBackup()),
      onImportMarkdown: () =>
          unawaited(const ImportMarkdownRoute().push(context)),
      detail: (id, open) => DiaryPage(
        key: ValueKey(id),
        diaryId: id,
        startInEdit: true,
        onOpenDiary: open,
        editorDateFormat: (time) => formatEditorDateTime(context, time),
        desktopPaneBuilder: (data, body) =>
            EditorPane.fromPaneData(data, child: body),
      ),
    );
  }
}

class DiaryPanes extends StatefulWidget {
  const DiaryPanes({
    super.key,
    required this.rows,
    required this.newDiary,
    required this.flush,
    required this.detail,
    required this.delete,
    this.totalCount,
    this.query = '',
    this.filterActive = false,
    this.isFirstUseEmpty = false,
    this.todayCount = 0,
    this.thisMonthCount = 0,
    this.streakDays = 0,
    this.draftId,
    this.resetDraft,
    this.empty = '',
    this.loading = false,
    this.more = false,
    this.loadMore,
    this.onSelectionChanged,
    this.onOpenSortFilter,
    this.onCopyText,
    this.onExportDiary,
    this.onSyncCloud,
    this.onLanReceive,
    this.onRestoreBackup,
    this.onImportMarkdown,
  });

  final List<DiaryListRow> rows;
  final int? totalCount;
  final int newDiary;
  final Future<bool> Function() flush;
  final Future<bool> Function(String) delete;
  final Widget Function(String?, ValueChanged<String>) detail;
  final String query;
  final bool filterActive;
  final bool isFirstUseEmpty;
  final int todayCount;
  final int thisMonthCount;
  final int streakDays;
  final String? Function()? draftId;
  final VoidCallback? resetDraft;
  final String empty;
  final bool loading, more;
  final VoidCallback? loadMore;
  final ValueChanged<bool>? onSelectionChanged;
  final ValueChanged<BuildContext>? onOpenSortFilter;
  final ValueChanged<String>? onCopyText;
  final void Function(BuildContext anchor, String id)? onExportDiary;
  final VoidCallback? onSyncCloud;
  final VoidCallback? onLanReceive;
  final VoidCallback? onRestoreBackup;
  final VoidCallback? onImportMarkdown;

  @override
  State<DiaryPanes> createState() => _DiaryPanesState();
}

class _DiaryPanesState extends State<DiaryPanes> {
  final _focus = FocusNode();
  final _activeRow = GlobalKey();
  final _scroll = ScrollController();
  String? selected;
  late bool draft = widget.newDiary > 0;
  bool busy = false;
  bool get hasSelection => draft || selected != null;

  @override
  void initState() {
    super.initState();
    widget.onSelectionChanged?.call(hasSelection);
  }

  @override
  void didUpdateWidget(DiaryPanes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.newDiary != widget.newDiary) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _select(null, create: true);
      });
    } else if (oldWidget.query != widget.query) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_scroll.hasClients) {
          _scroll.jumpTo(0);
        } else if (hasSelection &&
            widget.query.isNotEmpty &&
            !MListDetail.fitsWidth(
              context.size!.width,
              minDetailWidth: MoodiaryKVs.desktopMetadataVisible.get()!
                  ? 620
                  : 400,
            )) {
          _select(null);
        }
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _switch(FutureOr<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (hasSelection &&
          !await widget.flush().timeout(
            const Duration(seconds: 4),
            onTimeout: () => false,
          )) {
        if (mounted) toast.error(message: context.l10n.diary.saveFailed);
        return;
      }
      if (mounted) await action();
    } catch (_) {
      if (mounted) toast.error(message: context.l10n.diary.saveFailed);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _select(String? id, {bool create = false, bool reveal = false}) {
    if (!create && !draft && selected == id) return;
    unawaited(
      _switch(() async {
        if (draft && create) {
          // The null-id draft provider is shared until its last listener leaves.
          setState(() => draft = false);
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return;
          widget.resetDraft?.call();
        }
        setState(() {
          selected = id;
          draft = create;
        });
        widget.onSelectionChanged?.call(hasSelection);
        if (reveal) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final row = _activeRow.currentContext;
            if (row != null) {
              Scrollable.ensureVisible(row, alignmentPolicy: .keepVisibleAtEnd);
              Scrollable.ensureVisible(
                row,
                alignmentPolicy: .keepVisibleAtStart,
              );
            }
          });
        }
      }),
    );
  }

  void _delete(String id) => unawaited(
    _switch(() async {
      final current = draft ? widget.draftId?.call() : selected;
      if (await widget.delete(id) && mounted && current == id) {
        setState(() {
          selected = null;
          draft = false;
        });
        widget.onSelectionChanged?.call(hasSelection);
      }
    }),
  );

  KeyEventResult _move(FocusNode node, KeyEvent event) {
    final delta = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    if (delta == 0 || event is KeyUpEvent || widget.rows.isEmpty) {
      return KeyEventResult.ignored;
    }
    final index = widget.rows.indexWhere((row) => row.id == selected);
    final next = index < 0
        ? (delta > 0 ? 0 : widget.rows.length - 1)
        : (index + delta).clamp(0, widget.rows.length - 1);
    _select(widget.rows[next].id, reveal: true);
    if (next == widget.rows.length - 1 && widget.more) widget.loadMore?.call();
    return KeyEventResult.handled;
  }

  String _metadataLine(BuildContext context, DiaryListRow row) {
    final t = context.l10n;
    final weather =
        row.weatherText ??
        (row.weatherIcon == null
            ? null
            : ManualWeather.fromCode(row.weatherIcon!)?.label(context));
    return [
      if (row.mood case final mood?) mood.label(context),
      if (weather != null && weather.isNotEmpty) weather,
      if (row.placeName case final place? when place.isNotEmpty) place,
      if (row.imageCount > 0) t.media.imageCount(count: row.imageCount),
      if (row.videoCount > 0) t.media.videoCount(count: row.videoCount),
      if (row.audioCount > 0) t.media.audioCount(count: row.audioCount),
      if (row.fileCount > 0) t.media.fileCount(count: row.fileCount),
    ].join(' · ');
  }

  Widget _listHeader(BuildContext context) {
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final count = widget.totalCount ?? widget.rows.length;
    return SizedBox(
      height: 40,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 8, 0),
        child: Row(
          spacing: 6,
          children: [
            Text(
              t.desktop.diaries,
              style: typography.bodyMedium.emphasized.text,
            ),
            Text(
              t.diary.timelineMonthCount(count: count),
              style: typography.bodySmall.textMuted.tabular,
            ),
            const Spacer(),
            Builder(
              builder: (buttonContext) => MIconButton(
                size: .sm,
                tone: widget.filterActive ? .tonal : .plain,
                foregroundColor: widget.filterActive
                    ? colors.text
                    : colors.textMuted,
                tooltip: t.desktop.sortAndFilter,
                icon: const Icon(LucideIcons.listFilter, size: 16),
                onPressed: widget.onOpenSortFilter == null
                    ? null
                    : () => widget.onOpenSortFilter!(buttonContext),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _listRow(BuildContext context, DiaryListRow row, int index) {
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final platform = theme.platform;
    final isSelected = row.id == selected;
    final title = row.title.trim().split('\n').first;
    final meta = _metadataLine(context, row);
    final rowRadius = theme.containerBorderRadius(.group);

    void open() {
      _focus.requestFocus();
      _select(row.id);
    }

    return Builder(
      builder: (rowContext) {
        final contextMenu = <MMenuEntry<String>>[
          MMenuEntry(
            value: 'open',
            label: t.editor.toolbar.open,
            shortcut: const SingleActivator(LogicalKeyboardKey.enter),
            onSelected: open,
          ),
          MMenuEntry(
            value: 'copy_text',
            label: t.desktop.copyText,
            shortcut: MKeys.primary(
              LogicalKeyboardKey.keyC,
              platform: platform,
            ),
            onSelected: () => widget.onCopyText?.call(row.id),
          ),
          MMenuEntry(
            value: 'export',
            label: t.desktop.exportDiary,
            onSelected: () => widget.onExportDiary?.call(rowContext, row.id),
          ),
          const MMenuDivider(),
          MMenuEntry(
            value: 'delete',
            label: t.desktop.recycleDiary,
            shortcut: const SingleActivator(LogicalKeyboardKey.delete),
            isDestructive: true,
            onSelected: () => _delete(row.id),
          ),
        ];

        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Semantics(
            button: true,
            selected: isSelected,
            child: MInkWell(
              key: isSelected ? _activeRow : ValueKey(row.id),
              semanticButton: false,
              focusIndicator: .inset,
              borderRadius: rowRadius,
              backgroundColor: isSelected
                  ? colors.selected
                  : MColors.transparent,
              hoverColor: isSelected ? colors.selected : colors.fill,
              pressedColor: isSelected ? colors.selected : colors.fillHover,
              onTap: open,
              onSecondaryTapAt: (position) =>
                  MMenu.showAt(rowContext, position, entries: contextMenu),
              onLongPressStart: (details) => MMenu.showAt(
                rowContext,
                details.globalPosition,
                entries: contextMenu,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 2,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        Expanded(
                          child: Text(
                            title.isEmpty ? t.common.untitled : title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: typography.bodyMedium.emphasized.text,
                          ),
                        ),
                        Text(
                          formatDesktopRowDate(row.time),
                          style: typography.bodySmall.textMuted.tabular,
                        ),
                      ],
                    ),
                    if (row.excerpt.isNotEmpty)
                      Text(
                        row.excerpt,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: typography.bodySmall.textMuted,
                      ),
                    if (row.mood != null || meta.isNotEmpty)
                      Row(
                        spacing: 6,
                        children: [
                          if (row.mood case final mood?)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: mood.colorOf(context),
                              ),
                            ),
                          if (meta.isNotEmpty)
                            Expanded(
                              child: Text(
                                meta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: typography.bodySmall.textMuted,
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _list() {
    final t = context.l10n;
    final typography = context.theme.typography;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _listHeader(context),
        Expanded(
          child: widget.rows.isEmpty
              ? Center(
                  child: widget.loading
                      ? const MSpinner()
                      : Text(
                          widget.empty,
                          style: typography.bodyMedium.textMuted,
                        ),
                )
              : Focus(
                  focusNode: _focus,
                  onKeyEvent: _move,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (event) {
                      if (widget.more && event.metrics.extentAfter < 240) {
                        widget.loadMore?.call();
                      }
                      return false;
                    },
                    child: ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      itemCount: widget.rows.length + (widget.more ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == widget.rows.length) {
                          return MButton(
                            label: t.common.more,
                            onPressed: widget.loadMore,
                            variant: .plain,
                          );
                        }
                        final row = widget.rows[index];
                        final prev = index == 0
                            ? null
                            : widget.rows[index - 1].time;
                        final showMonth =
                            prev?.year != row.time.year ||
                            prev?.month != row.time.month;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (showMonth)
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  10,
                                  index == 0 ? 4 : 10,
                                  10,
                                  4,
                                ),
                                child: Text(
                                  formatDesktopMonthGroup(context, row.time),
                                  style: typography.bodySmall.textMuted,
                                ),
                              ),
                            _listRow(context, row, index),
                          ],
                        );
                      },
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isFirstUseEmpty && !hasSelection) {
      return DesktopEmptyState(
        onNewDiary: () => _select(null, create: true),
        onSyncCloud: widget.onSyncCloud,
        onLanReceive: widget.onLanReceive,
        onRestoreBackup: widget.onRestoreBackup,
        onImportMarkdown: widget.onImportMarkdown,
      );
    }

    const width = MoodiaryKVs.desktopListWidth;
    const visible = MoodiaryKVs.desktopMetadataVisible;
    return LayoutBuilder(
      builder: (context, box) {
        return ValueListenableBuilder(
          valueListenable: visible.getNotifier(),
          builder: (context, show, _) {
            final minDetail = hasSelection && show ? 620.0 : 400.0;
            final compact = !MListDetail.fitsWidth(
              box.maxWidth,
              minDetailWidth: minDetail,
            );
            return AbsorbPointer(
              absorbing: busy,
              child: MListDetail(
                listWidth: width.get(),
                onListWidthChanged: width.set,
                minDetailWidth: minDetail,
                singlePane: hasSelection ? .detail : .list,
                list: _list(),
                detail: Column(
                  children: [
                    if (compact && hasSelection)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: MIconButton(
                          icon: const Icon(LucideIcons.arrowLeft),
                          tooltip: context.l10n.desktop.showList,
                          onPressed: () => _select(null),
                        ),
                      ),
                    Expanded(
                      child: hasSelection
                          ? widget.detail(selected, _select)
                          : DesktopNoSelectionView(
                              todayCount: widget.todayCount,
                              thisMonthCount: widget.thisMonthCount,
                              streakDays: widget.streakDays,
                              onNewDiary: () => _select(null, create: true),
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class DesktopNoSelectionView extends StatelessWidget {
  const DesktopNoSelectionView({
    super.key,
    required this.todayCount,
    required this.thisMonthCount,
    required this.streakDays,
    required this.onNewDiary,
    this.now,
  });

  final int todayCount;
  final int thisMonthCount;
  final int streakDays;
  final VoidCallback onNewDiary;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final typography = context.theme.typography;
    final date = now ?? DateTime.now();
    final headline = todayCount == 0
        ? t.desktop.noDiaryToday
        : t.desktop.writtenTodayCount(count: todayCount);
    final statsParts = <String>[
      t.desktop.monthWrittenCount(count: thisMonthCount),
      if (streakDays > 0) t.desktop.streakDaysCount(count: streakDays),
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(48, 24, 48, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatDesktopMonthDayWeekday(context, date),
              textAlign: TextAlign.center,
              style: typography.bodySmall.textMuted,
            ),
            const SizedBox(height: 4),
            Text(
              headline,
              textAlign: TextAlign.center,
              style: typography.titleLarge.emphasized.text,
            ),
            const SizedBox(height: 4),
            Text(
              statsParts.join(' · '),
              textAlign: TextAlign.center,
              style: typography.bodyMedium.textMuted,
            ),
            const SizedBox(height: 24),
            _PrimaryNewDiaryButton(onPressed: onNewDiary),
          ],
        ),
      ),
    );
  }
}

class DesktopEmptyState extends StatelessWidget {
  const DesktopEmptyState({
    super.key,
    required this.onNewDiary,
    this.onSyncCloud,
    this.onLanReceive,
    this.onRestoreBackup,
    this.onImportMarkdown,
  });

  final VoidCallback onNewDiary;
  final VoidCallback? onSyncCloud;
  final VoidCallback? onLanReceive;
  final VoidCallback? onRestoreBackup;
  final VoidCallback? onImportMarkdown;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 64),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: MuiShape.decoration(
                color: colors.fill,
                borderRadius: BorderRadius.circular(MuiRadius.forHeight(56)),
              ),
              child: SizedBox.square(
                dimension: 56,
                child: Center(
                  child: Icon(
                    LucideIcons.bookOpen,
                    size: 26,
                    color: colors.text,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              t.desktop.emptyTitle,
              textAlign: TextAlign.center,
              style: typography.titleLarge.emphasized.text,
            ),
            const SizedBox(height: 4),
            Text(
              t.desktop.emptySubtitle,
              textAlign: TextAlign.center,
              style: typography.bodyMedium.textMuted,
            ),
            const SizedBox(height: 16),
            _PrimaryNewDiaryButton(onPressed: onNewDiary),
            const SizedBox(height: 32),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: MListGroup(
                showLeadingIcons: true,
                dividerIndent: MListTile.leadingTextInsetOf(context),
                children: [
                  MListHeader(
                    title: t.desktop.emptyAlreadyHaveDiaries,
                    first: true,
                  ),
                  MListTile(
                    leading: const Icon(LucideIcons.cloud),
                    title: t.desktop.emptySyncCloud,
                    subtitle: t.desktop.emptySyncCloudSubtitle,
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: onSyncCloud,
                  ),
                  MListTile(
                    leading: const Icon(LucideIcons.smartphone),
                    title: t.desktop.emptyLanReceive,
                    subtitle: t.desktop.emptyLanReceiveSubtitle,
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: onLanReceive,
                  ),
                  MListTile(
                    leading: const Icon(LucideIcons.rotateCcw),
                    title: t.desktop.emptyRestoreBackup,
                    subtitle: t.desktop.emptyRestoreBackupSubtitle,
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: onRestoreBackup,
                  ),
                  MListTile(
                    leading: const Icon(LucideIcons.download),
                    title: t.desktop.emptyImportMarkdown,
                    subtitle: t.desktop.emptyImportMarkdownSubtitle,
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: onImportMarkdown,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrimaryNewDiaryButton extends StatelessWidget {
  const _PrimaryNewDiaryButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final density = theme.density;
    final typography = theme.typography;
    final shortcut = MKeys.label(
      MKeys.primary(LogicalKeyboardKey.keyN, platform: theme.platform),
      platform: theme.platform,
    );

    return MInkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(
        MuiRadius.forHeight(density.controlMd),
      ),
      backgroundColor: colors.accent,
      hoverColor: colors.accentHover,
      pressedColor: colors.accentPressed,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: density.controlMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(
                LucideIcons.plus,
                size: density.icon,
                color: colors.onAccent,
              ),
              Text(
                context.l10n.app.homePageAddDiaryButton,
                style: typography.labelLarge.onAccent,
              ),
              Text(
                shortcut,
                style: typography.bodyMedium.withColor(
                  colors.onAccent.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
