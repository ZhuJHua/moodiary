import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart'
    show
        EditControllerProvider,
        editControllerProvider,
        TagPickerSheet,
        TagSelection;
import 'package:moodiary_export/moodiary_export.dart' show restoreBackup;
import 'package:moodiary_files/moodiary_files.dart' show AppFiles;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../settings/desktop_settings_view.dart';
import '../window/desktop_window.dart';
import 'data_location.dart';
import 'desktop_dates.dart';
import 'diary_export.dart';
import 'editor_pane.dart';
import 'navigation.dart';

part 'diary_selection.dart';

class DiaryListRow {
  const DiaryListRow({
    required this.id,
    required this.title,
    required this.time,
    this.excerpt = '',
    this.categoryId,
    this.mood,
    this.weatherIcon,
    this.weatherText,
    this.placeName,
    this.cover,
    this.words = 0,
    this.imageCount = 0,
    this.videoCount = 0,
    this.audioCount = 0,
    this.fileCount = 0,
  });

  factory DiaryListRow.fromSummary(DiarySummary diary, String? place) {
    final (title, excerpt) = _splitText(diary.heading, diary.contentPreview);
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
      placeName: place,
      cover: diary.visualMedia.firstOrNull,
      imageCount: images,
      videoCount: videos,
      audioCount: diary.audioCount,
      fileCount: diary.fileCount,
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

  factory DiaryListRow.fromDiary(
    Diary diary,
    String? place, {
    String? markedExcerpt,
    bool countWords = false,
  }) {
    final heading = TiptapContent.extractLeadHeading(diary.content);
    final text = MediaMarkup.body(diary.contentText).trim();
    final first = text.split('\n').first;
    final title = heading.isEmpty ? first : heading;
    final plain = markedExcerpt
        ?.replaceAll(searchHitStart, '')
        .replaceAll(searchHitEnd, '')
        .trim();
    final showSnippet =
        plain != null &&
        plain.isNotEmpty &&
        (title.isEmpty || !plain.startsWith(title));
    final image = diary.imageName.firstOrNull,
        cover = image ?? diary.videoName.firstOrNull;
    return DiaryListRow(
      words: countWords ? TiptapContent.countCharacters(diary.contentText) : 0,
      categoryId: diary.categoryId,
      id: diary.id,
      title: title,
      excerpt: showSnippet
          ? markedExcerpt!.replaceAll('\n', ' ')
          : (text.startsWith(title) ? text.substring(title.length) : text)
                .trim()
                .replaceAll('\n', ' '),
      time: diary.time.toLocal(),
      mood: diary.mood,
      weatherIcon: diary.weather?.icon,
      weatherText: diary.weather?.text,
      placeName: place,
      imageCount: diary.imageName.length,
      videoCount: diary.videoName.length,
      audioCount: diary.audioName.length,
      fileCount: diary.fileName.length,
      cover: cover == null
          ? null
          : DiaryVisualMedia(name: cover, isVideo: image == null),
    );
  }

  final String id;
  final String? categoryId;
  final String title;
  final String excerpt;
  final DateTime time;
  final DiaryMood? mood;
  final String? weatherIcon;
  final String? weatherText;
  final String? placeName;
  final DiaryVisualMedia? cover;
  final int words;
  final int imageCount;
  final int videoCount;
  final int audioCount;
  final int fileCount;
}

class DiaryWorkspace extends ConsumerStatefulWidget {
  const DiaryWorkspace({
    super.key,
    required this.openRequest,
    required this.openId,
    required this.draftDay,
    required this.newDiary,
  });

  final DateTime? draftDay;
  final int openRequest;
  final String? openId;
  final int newDiary;

  @override
  ConsumerState<DiaryWorkspace> createState() => _DiaryWorkspaceState();
}

class _DiaryWorkspaceState extends ConsumerState<DiaryWorkspace> {
  String? _draftCategory;
  EditControllerProvider get draftProvider => editControllerProvider(
    null,
    defaultType: .tiptap,
    defaultCategoryId: _draftCategory,
  );
  bool _hasSelection = false;
  bool _cards = false;
  bool _grouped = true;
  bool? _reportedEmpty;

  @override
  void initState() {
    super.initState();
    if (widget.newDiary > 0) {
      _draftCategory = ref.read(homeDiaryFilterProvider).categoryId;
    }
    if (widget.newDiary > 0 && widget.openId == null) _prepareDraft();
  }

  List<String> _changingPlaces = const [];

  void _reconcilePlaces([List<Place>? previous]) {
    final state = ref.read(placeControllerProvider);
    if (state is! AsyncData<List<Place>>) return;
    bool missing(String? id) =>
        id != null &&
        !_changingPlaces.contains(id) &&
        // Undo publishes several upserts. Only a disappearance is a deletion.
        (previous == null || previous.any((place) => place.id == id)) &&
        !state.value.any((place) => place.id == id);
    if (missing(ref.read(homeDiaryFilterProvider).placeId)) {
      ref.read(homeDiaryFilterProvider.notifier).reset();
    }
    if (ref.read(draftProvider.exists) &&
        missing(ref.read(draftProvider).value?.placeId)) {
      final editor = ref.read(draftProvider.notifier);
      if (!editor.isPersisted) editor.changePlace(null);
    }
  }

  PlaceDraft? _placeDraft() {
    final provider = draftProvider;
    if (!ref.read(provider.exists)) return null;
    final draft = ref.read(provider).value;
    if (draft == null) return null;
    final editor = ref.read(provider.notifier);
    void changePlace(String? placeId) {
      if (!mounted || !ref.read(provider.exists)) return;
      final current = ref.read(provider).value;
      if (current?.id == draft.id &&
          current?.placeId == draft.placeId &&
          !editor.isPersisted) {
        editor.changePlace(placeId);
      }
    }

    return (
      id: draft.id,
      placeId: draft.placeId,
      changePlace: editor.isPersisted ? null : changePlace,
    );
  }

  Future<void> _changePlaces(
    List<String> removed,
    Future<void> Function(PlaceDraft?) commit,
  ) async {
    // A local merge emits deletions before the kept ID reaches the draft.
    _changingPlaces = removed;
    try {
      await desktopWindow.exitBarrier.runWrite(() => commit(_placeDraft()));
    } finally {
      _changingPlaces = const [];
      if (mounted && removed.isNotEmpty) _reconcilePlaces();
    }
  }

  void _prepareDraft() {
    final date = widget.draftDay;
    final filter = ref.read(homeDiaryFilterProvider);
    final tagId = filter.tagName == null
        ? null
        : ref
              .read(tagsByIdProvider)
              .value
              ?.values
              .where((tag) => !tag.deleted && tag.name == filter.tagName)
              .firstOrNull
              ?.id;
    if (date != null || tagId != null || filter.placeId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final editor = ref.read(draftProvider.notifier);
          if (date != null) editor.changeDate(date);
          if (tagId != null) editor.changeTags([tagId]);
          final placeId = filter.placeId;
          if (placeId != null) {
            if (ref.read(placeMapProvider).containsKey(placeId)) {
              editor.changePlace(placeId);
            } else {
              _reconcilePlaces();
            }
          }
        }
      });
    }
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
    if (_hasSelection != selected) {
      _hasSelection = selected;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      DesktopScope.maybeOf(context)?.setHasSelectedDiary(selected);
    });
  }

  Future<List<String>> _delete(
    DiaryControllerProvider provider,
    Set<String> ids,
  ) async {
    final repo = ref.read(diaryRepositoryProvider);
    final overlay = Navigator.of(context).overlay!.context;
    final undo = context.l10n.common.undo;
    final moved = await ref.read(provider.notifier).softDeleteByIds(ids);
    if (!mounted) return moved;
    // The offstage list's watched selection may be paused between deletions.
    final selection = ref.read(diarySelectionProvider);
    if (moved.any(selection.contains)) {
      ref
          .read(diarySelectionProvider.notifier)
          .selectAll(selection.difference(moved.toSet()));
    }
    if (!overlay.mounted) return moved;
    showRecycleResult(overlay, repo, moved, ids.length, undo);
    return moved;
  }

  Future<void> _restoreBackup() => restoreBackup(context, ref, desktop: true);

  Future<void> _moveToCategory(String id, String? category) =>
      _editMetadata(id, category: category);

  Future<void> _editMetadata(
    String id, {
    String? category,
    List<String>? addTags,
  }) async {
    final provider = editControllerProvider(id, defaultType: .tiptap);
    final sub = ref.listenManual(provider, (_, _) {});
    try {
      final current = await ref.read(provider.future);
      if (!mounted || !current.show) return;
      final editor = ref.read(provider.notifier);
      if (addTags == null) {
        if (current.categoryId == category) return;
        editor.changeCategory(category);
      } else {
        final tags = {...current.tagIds, ...addTags};
        if (tags.length == current.tagIds.length) return;
        editor.changeTags(tags.toList());
      }
      if (await editor.autoSave() == .failed) {
        if (mounted) {
          if (addTags == null) {
            editor.changeCategory(current.categoryId);
          } else {
            editor.changeTags(current.tagIds);
          }
        }
        throw StateError('Diary metadata update failed');
      }
    } finally {
      sub.close();
    }
  }

  Future<void> _openSortFilterMenu(BuildContext anchor) async {
    var sort = MoodiaryKVs.homeSortMode.get() ?? DiarySort.timeDesc.number;
    var filter = ref.read(homeDiaryFilterProvider);
    final categories = ref.read(orderedCategoriesProvider).value ?? const [];
    final counts = ref.read(categoryDiaryCountsProvider).value;
    await MMenu.showBuilder<void>(
      anchor,
      alignEnd: true,
      builder: (menuContext, rebuild) {
        final t = menuContext.l10n;
        MMenuEntry<void> option(
          String label,
          bool selected,
          VoidCallback apply, {
          int? count,
          bool checkOnly = true,
        }) => MMenuEntry<void>(
          value: null,
          label: label,
          selected: selected,
          checkOnly: checkOnly,
          trailingText: count?.toString(),
          closeOnSelect: false,
          onSelected: () {
            if (selected || !mounted) return;
            apply();
            rebuild();
          },
        );
        MMenuEntry<void> category(String label, DiaryFilter next, int? count) =>
            option(
              label,
              filter == next,
              () {
                filter = next;
                ref.read(homeDiaryFilterProvider.notifier).select(next);
              },
              count: count,
              checkOnly: false,
            );
        return [
          if (MediaQuery.sizeOf(anchor).width < detailsBreakpoint) ...[
            MMenuEntry<void>(
              value: null,
              label: t.diary.knowledgeGraph,
              icon: LucideIcons.waypoints,
              onSelected: () => DesktopScope.of(context).showGraph(),
            ),
            const MMenuDivider(),
          ],
          MMenuHeader(t.desktop.view),
          option(
            t.desktop.compactList,
            !_cards,
            () => setState(() => _cards = false),
          ),
          option(
            t.desktop.photoCards,
            _cards,
            () => setState(() => _cards = true),
          ),
          const MMenuDivider(),
          MMenuHeader(t.diary.sortTitle),
          for (final item in DiarySort.values)
            option(
              switch (item) {
                .timeDesc => t.diary.sortNewestFirst,
                .timeAsc => t.diary.sortOldestFirst,
                .lastModifiedDesc => t.diary.sortModifiedFirst,
              },
              sort == item.number,
              () {
                sort = item.number;
                MoodiaryKVs.homeSortMode.set(sort);
              },
            ),
          const MMenuDivider(),
          MMenuHeader(t.desktop.group),
          option(
            t.desktop.groupMonth,
            _grouped,
            () => setState(() => _grouped = true),
          ),
          option(
            t.desktop.ungroup,
            !_grouped,
            () => setState(() => _grouped = false),
          ),
          const MMenuDivider(),
          MMenuHeader(t.common.category),
          category(
            t.diary.categoryAllDiary,
            const DiaryFilter.all(),
            counts?.total,
          ),
          for (final c in categories)
            category(
              c.categoryName,
              DiaryFilter.category(c.id),
              counts == null ? null : counts.byCategory[c.id] ?? 0,
            ),
          category(
            t.diary.categoryNoCategory,
            const DiaryFilter.uncategorized(),
            counts == null ? null : _uncategorized(counts),
          ),
        ];
      },
    );
  }

  int _uncategorized(({int total, Map<String, int> byCategory}) counts) =>
      counts.total - counts.byCategory.values.fold<int>(0, (a, b) => a + b);

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(homeDiaryFilterProvider);
    final provider = diaryControllerProvider(
      categoryId: filter.categoryId,
      uncategorized: filter.uncategorized,
      tagName: filter.tagName,
      placeId: filter.placeId,
    );
    final page = ref.watch(provider);
    final places = ref.watch(placeMapProvider);
    ref.listen(
      placeControllerProvider,
      (before, _) => _reconcilePlaces(before?.value),
    );
    final stats = ref.watch(dashboardControllerProvider).value;
    final categories =
        ref.watch(orderedCategoriesProvider).value ?? const <Category>[];
    final categoryCounts = ref.watch(categoryDiaryCountsProvider).value;

    final rows = <DiaryListRow>[
      for (final diary in page.value?.items ?? const <DiarySummary>[]) ...[
        DiaryListRow.fromSummary(diary, places[diary.placeId]?.name),
      ],
    ];

    final more = page.value?.hasMore ?? false;
    final refill =
        rows.isEmpty &&
        more &&
        !page.hasError &&
        page.value?.loadMoreError == null;
    if (refill && !page.isLoading && !page.requireValue.isLoadingMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            ref.read(homeDiaryFilterProvider) == filter &&
            identical(ref.read(provider), page)) {
          unawaited(ref.read(provider.notifier).loadMore());
        }
      });
    }
    final isFirstUseEmpty =
        filter.isAll &&
        !page.isLoading &&
        !page.hasError &&
        !more &&
        rows.isEmpty;
    _syncNavEmpty(isFirstUseEmpty && !_hasSelection);

    final totalCount = filter.isAll
        ? (categoryCounts?.total ?? rows.length)
        : filter.categoryId != null
        ? (categoryCounts?.byCategory[filter.categoryId!] ?? rows.length)
        : filter.uncategorized && categoryCounts != null
        ? _uncategorized(categoryCounts)
        : filter.placeId != null
        ? (ref.watch(placeFootprintsProvider).value?[filter.placeId]?.count ??
              rows.length)
        : filter.tagName != null
        ? (ref
                  .watch(tagCatalogProvider)
                  .value
                  ?.usage
                  .where((tag) => tag.name == filter.tagName)
                  .firstOrNull
                  ?.count ??
              rows.length)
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

    final category = categories
        .where((c) => c.id == filter.categoryId)
        .firstOrNull;
    return DiaryPanes(
      rows: rows,
      filter: filter,
      filterCategory: category,
      totalCount: totalCount,
      dailyCounts: filter.isAll ? stats?.byDay : null,
      openId: widget.openId,
      openRequest: widget.openRequest,
      filterName: filter.isAll
          ? null
          : filter.placeId != null
          ? places[filter.placeId]?.name ?? context.l10n.diary.mapPlaces
          : filter.tagName != null
          ? '#${filter.tagName}'
          : category?.categoryName ?? context.l10n.diary.categoryNoCategory,
      clearFilter: ref.read(homeDiaryFilterProvider.notifier).reset,
      categories: categories,
      cards: _cards,
      grouped: _grouped,
      onMove: _moveToCategory,
      deleteMany: (ids) => _delete(provider, ids),
      onSelect: ref.read(diarySelectionProvider.notifier).toggle,
      replaceSelection: ref.read(diarySelectionProvider.notifier).selectAll,
      loadSelected: (ids) async {
        final repo = ref.read(diaryRepositoryProvider);
        final rows = <String, DiaryListRow>{};
        final keys = ids.toList();
        for (var offset = 0; offset < keys.length; offset += 500) {
          final chunk = keys.sublist(
            offset,
            (offset + 500).clamp(0, keys.length),
          );
          for (final d in await repo.getDiariesByIds(chunk)) {
            if (d.show) {
              rows[d.id] = DiaryListRow.fromDiary(d, null, countWords: true);
            }
          }
        }
        return [for (final id in keys) ?rows[id]];
      },
      addTags: (id, tags) => _editMetadata(id, addTags: tags),
      selection: ref.watch(diarySelectionProvider),
      clearSelection: ref.read(diarySelectionProvider.notifier).clear,
      isFirstUseEmpty: isFirstUseEmpty,
      todayCount: todayCount,
      thisMonthCount: thisMonthCount,
      streakDays: streakDays,
      draftId: () => ref.read(draftProvider).value?.id,
      draftPlace: () => ref.read(draftProvider).value?.placeId,
      changePlaces: _changePlaces,
      retainDraft: () => ref.listenManual(draftProvider, (_, _) {}).close,
      draftSaved: () => ref.read(draftProvider.notifier).isPersisted,
      resetDraft: () => ref.invalidate(draftProvider),
      prepareDraft: () {
        _draftCategory = filter.categoryId;
        _prepareDraft();
      },
      newDiary: widget.newDiary,
      loading: page.isLoading || refill,
      empty: page.hasError
          ? context.l10n.common.loadFailed
          : context.l10n.diary.tabViewEmpty,
      more: more,
      loadMore: () => unawaited(ref.read(provider.notifier).loadMore()),
      flush: ref.read(openDiaryRegistryProvider).flushPendingEdits,
      delete: (id) async => (await _delete(provider, {id})).isNotEmpty,
      onSelectionChanged: _onSelectionChanged,
      onOpenSortFilter: _openSortFilterMenu,
      onExportDiary: (anchor, id) =>
          unawaited(ref.read(diaryShareHandlerProvider)(anchor, id)),
      onSyncCloud: () =>
          DesktopScope.maybeOf(context)?.settings(BackupSyncRoute.path),
      onLanReceive: () =>
          DesktopScope.of(context).settings(LanReceiveRoute.path),
      onRestoreBackup: () => unawaited(_restoreBackup()),
      onImportMarkdown: () =>
          DesktopScope.of(context).settings(ImportMarkdownRoute.path),
      detail: (id, open) => DiaryPage(
        key: ValueKey(id),
        diaryId: id,
        initialCategoryId: id == null ? _draftCategory : null,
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
    this.dailyCounts,
    this.openRequest = 0,
    this.openId,
    this.filter = const DiaryFilter.all(),
    this.filterName,
    this.filterCategory,
    this.clearFilter,
    this.cards = false,
    this.grouped = true,
    this.categories = const [],
    this.onMove,
    this.deleteMany,
    this.onSelect,
    this.replaceSelection,
    this.loadSelected,
    this.addTags,
    this.selection = const {},
    this.clearSelection,
    this.isFirstUseEmpty = false,
    this.todayCount = 0,
    this.thisMonthCount = 0,
    this.streakDays = 0,
    this.draftId,
    this.draftPlace,
    this.changePlaces,
    this.draftSaved,
    this.retainDraft,
    this.resetDraft,
    this.prepareDraft,
    this.empty = '',
    this.loading = false,
    this.more = false,
    this.loadMore,
    this.onSelectionChanged,
    this.onOpenSortFilter,
    this.onExportDiary,
    this.onSyncCloud,
    this.onLanReceive,
    this.onRestoreBackup,
    this.onImportMarkdown,
  });

  final List<DiaryListRow> rows;
  final int? totalCount;
  final Map<DateTime, DayWriting>? dailyCounts;
  final int newDiary;
  final Future<bool> Function() flush;
  final Future<bool> Function(String) delete;
  final Widget Function(String?, ValueChanged<String>) detail;
  final int openRequest;
  final String? openId;
  final DiaryFilter filter;
  final String? filterName;
  final Category? filterCategory;
  final VoidCallback? clearFilter, clearSelection;
  final bool cards, grouped;
  final List<Category> categories;
  final Future<void> Function(String, String?)? onMove;
  final Future<List<String>> Function(Set<String>)? deleteMany;
  final ValueChanged<String>? onSelect;
  final ValueChanged<Iterable<String>>? replaceSelection;
  final Future<List<DiaryListRow>> Function(Set<String>)? loadSelected;
  final Future<void> Function(String, List<String>)? addTags;
  final Set<String> selection;
  final bool isFirstUseEmpty;
  final int todayCount;
  final int thisMonthCount;
  final int streakDays;
  final String? Function()? draftId;
  final String? Function()? draftPlace;
  final PlaceChangeGuard? changePlaces;
  final bool Function()? draftSaved;
  final VoidCallback Function()? retainDraft;
  final VoidCallback? resetDraft, prepareDraft;
  final String empty;
  final bool loading, more;
  final VoidCallback? loadMore;
  final ValueChanged<bool>? onSelectionChanged;
  final ValueChanged<BuildContext>? onOpenSortFilter;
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
  late String? selected = widget.openId;
  late bool draft = widget.newDiary > 0 && widget.openId == null;
  bool busy = false;
  bool multi = false;
  bool _checkFilteredSelection = false;
  String? get currentId => draft ? widget.draftId?.call() : selected;
  String? _anchor;
  String? _cursor;
  Set<String>? _rangeBase;
  List<DiaryListRow>? _selectionRows;
  int _selectionRequest = 0;

  bool get _selectionReady => multi && (_selectionRows?.isNotEmpty ?? false);

  Future<bool> _loadSelection() async {
    final request = ++_selectionRequest;
    final ids = widget.selection;
    _selectionRows = null;
    List<DiaryListRow> rows;
    try {
      rows =
          await (widget.loadSelected?.call(ids) ??
              Future.value([
                for (final row in widget.rows)
                  if (ids.contains(row.id)) row,
              ]));
    } catch (_) {
      rows = const [];
    }
    if (!mounted ||
        !multi ||
        request != _selectionRequest ||
        ids != widget.selection) {
      return false;
    }
    final found = rows.map((r) => r.id).toSet();
    setState(
      () => _selectionRows = found.containsAll(ids) && rows.length == ids.length
          ? rows
          : const [],
    );
    return _selectionReady;
  }

  DesktopNavigation? _nav;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _nav = DesktopScope.maybeOf(context);
    _nav?.recycleCurrent = _recycleCurrent;
    _nav?.recycleEntry = _delete;
    _nav?.guardPlaceChange = _guardPlaceChange;
  }

  Future<void> _guardPlaceChange(
    List<String> removed,
    Future<void> Function(PlaceDraft?) commit,
  ) =>
      _switch(() => widget.changePlaces?.call(removed, commit) ?? commit(null));

  void _recycleCurrent() {
    final id = currentId;
    if (mounted &&
        !multi &&
        id != null &&
        (!draft || widget.draftSaved?.call() == true)) {
      _delete(id);
    }
  }

  VoidCallback? _releaseDraft;

  void _endMulti() {
    final release = _releaseDraft;
    _releaseDraft = null;
    if (release != null) {
      // Wait for DiaryPage to subscribe again before dropping the last listener.
      WidgetsBinding.instance.addPostFrameCallback((_) => release());
    }
    _nav?.selectAllEntries = null;
    _selectionRequest++;
    _selectionRows = null;
    _anchor = _cursor = null;
    _rangeBase = null;
    widget.clearSelection?.call();
    setState(() => multi = false);
    widget.onSelectionChanged?.call(hasSelection);
  }

  void _startMulti([String? id]) => unawaited(
    _switch(() {
      // Reopen an already saved draft by ID after the editor unmounts.
      if (draft && (widget.draftSaved?.call() ?? false)) {
        selected = currentId;
        draft = false;
      } else if (draft) {
        // Keep the blank editor state alive while the summary replaces DiaryPage.
        _releaseDraft ??= widget.retainDraft?.call();
      }
      widget.clearSelection?.call();
      _nav?.selectAllEntries = _selectAll;
      _anchor = _cursor = id;
      if (id != null) widget.onSelect?.call(id);
      setState(() => multi = true);
      unawaited(_loadSelection());
      widget.onSelectionChanged?.call(false);
      _focus.requestFocus();
    }),
  );

  void _toggle(String id) {
    if (busy) return;
    setState(() => _cursor = id);
    if (HardwareKeyboard.instance.isShiftPressed && _anchor != null) {
      _extendTo(id);
    } else {
      _rangeBase = null;
      _anchor = id;
      widget.onSelect?.call(id);
    }
  }

  void _extendTo(String id) {
    final rows = widget.rows;
    final end = rows.indexWhere((row) => row.id == id);
    if (end < 0) return;
    var start = rows.indexWhere((row) => row.id == _anchor);
    if (start < 0) {
      _anchor = id;
      start = end;
    }
    _rangeBase ??= {...widget.selection};
    widget.replaceSelection?.call({
      ..._rangeBase!,
      ...rows
          .getRange(start < end ? start : end, (start > end ? start : end) + 1)
          .map((row) => row.id),
    });
  }

  void _selectAll() {
    if (busy || !multi) return;
    _rangeBase = null;
    widget.replaceSelection?.call(widget.rows.map((row) => row.id));
  }

  Future<void> _moveMany(BuildContext anchor) => _applyMany<String, String>(
    pick: () => MMenu.show<String>(
      anchor,
      entries: [
        for (final c in widget.categories)
          MMenuEntry(value: c.id, label: c.categoryName),
        MMenuEntry(value: '', label: context.l10n.editor.noCategory),
      ],
    ),
    resolve: (choice) => choice,
    update: (id, choice) => widget.onMove!(id, choice.isEmpty ? null : choice),
  );

  Future<void> _tagMany() => _applyMany<TagSelection, List<String>>(
    pick: () => TagPickerSheet.pick(context, tagIds: const []),
    resolve: (selection) => selection.resolve(context),
    update: (id, tags) => widget.addTags!(id, tags),
  );

  Future<void> _applyMany<C extends Object, T extends Object>({
    required Future<C?> Function() pick,
    required FutureOr<T?> Function(C choice) resolve,
    required Future<void> Function(String id, T value) update,
  }) {
    final ids = {...widget.selection};
    return _switch(() async {
      if (!multi) return;
      final choice = await pick();
      if (!mounted || !multi || choice == null) return;
      await desktopWindow.exitBarrier.runWrite(() async {
        final value = await resolve(choice);
        if (value == null) return;
        final remaining = {...ids};
        try {
          for (final id in ids) {
            if (!mounted) throw StateError('Batch interrupted');
            await update(id, value);
            remaining.remove(id);
          }
        } finally {
          if (mounted && multi) {
            if (remaining.isEmpty) {
              _endMulti();
            } else {
              widget.replaceSelection?.call(remaining);
            }
          }
        }
      });
    });
  }

  void _deleteMany() {
    if (busy || !_selectionReady || widget.deleteMany == null) return;
    final ids = widget.selection;
    unawaited(
      desktopWindow.exitBarrier.runWrite(
        () => _switch(() async {
          // Another retained section may have recycled a row since the summary loaded.
          if (ids != widget.selection ||
              !_selectionReady ||
              !await _loadSelection()) {
            return;
          }
          final current = currentId;
          final moved = await widget.deleteMany!(ids);
          if (!mounted) return;
          if (moved.contains(current)) {
            setState(() {
              selected = null;
              draft = false;
            });
            widget.onSelectionChanged?.call(false);
          }
          _endMulti();
        }),
      ),
    );
  }

  bool get hasSelection => draft || selected != null;

  @override
  void initState() {
    super.initState();
    widget.onSelectionChanged?.call(hasSelection);
  }

  @override
  void didUpdateWidget(DiaryPanes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (multi && oldWidget.selection != widget.selection) {
      unawaited(_loadSelection());
    }
    final filterChanged = oldWidget.filter != widget.filter;
    if (oldWidget.newDiary != widget.newDiary) {
      _checkFilteredSelection = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _select(null, create: true);
      });
    } else if (oldWidget.openRequest != widget.openRequest) {
      _checkFilteredSelection = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _select(widget.openId, reveal: true);
      });
    } else if (filterChanged) {
      _checkFilteredSelection = !widget.filter.isAll && hasSelection;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (multi) _endMulti();
        if (_scroll.hasClients) {
          _scroll.jumpTo(0);
        }
      });
    }
    if (_checkFilteredSelection && !widget.loading) {
      _checkFilteredSelection = false;
      final id = currentId;
      final matchesDraft =
          draft &&
          widget.filter.placeId != null &&
          widget.filter.placeId == widget.draftPlace?.call();
      if (!matchesDraft && !widget.rows.any((row) => row.id == id)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && currentId == id) _select(null);
        });
      }
    }
  }

  @override
  void dispose() {
    _releaseDraft?.call();
    if (_nav?.recycleCurrent == _recycleCurrent) {
      _nav?.recycleCurrent = null;
      _nav?.recycleEntry = null;
      _nav?.guardPlaceChange = null;
      _nav?.selectAllEntries = null;
    }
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
    if (!multi && !create && !draft && selected == id) return;
    unawaited(
      _switch(() async {
        if (multi) _endMulti();
        if (create && _scroll.hasClients) _scroll.jumpTo(0);
        if (draft && create) {
          // The null-id draft provider is shared until its last listener leaves.
          setState(() => draft = false);
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return;
          widget.resetDraft?.call();
        }
        if (create) widget.prepareDraft?.call();
        setState(() {
          selected = id;
          draft = create;
        });
        widget.onSelectionChanged?.call(hasSelection);
        if (reveal) _revealActive();
      }),
    );
  }

  void _revealActive() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _activeRow.currentContext;
      if (row != null) {
        Scrollable.ensureVisible(row, alignmentPolicy: .keepVisibleAtEnd);
        Scrollable.ensureVisible(row, alignmentPolicy: .keepVisibleAtStart);
      }
    });
  }

  void _delete(String id) => unawaited(
    _switch(() async {
      final current = draft ? widget.draftId?.call() : selected;
      if (!await widget.delete(id) || !mounted) return;
      if (multi) {
        _rangeBase?.remove(id);
        if (_anchor == id) _anchor = null;
        if (_cursor == id) _cursor = null;
      }
      if (current == id) {
        setState(() {
          selected = null;
          draft = false;
        });
        widget.onSelectionChanged?.call(hasSelection);
      }
    }),
  );

  KeyEventResult _move(FocusNode node, KeyEvent event) {
    final current = multi ? _cursor : currentId;
    final delete = context.theme.platform == TargetPlatform.macOS
        ? LogicalKeyboardKey.backspace
        : LogicalKeyboardKey.delete;
    if (event is KeyDownEvent && event.logicalKey == delete) {
      if (multi) {
        _deleteMany();
      } else {
        _recycleCurrent();
      }
      return .handled;
    }
    if (multi &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.space) {
      final id = current ?? widget.rows.firstOrNull?.id;
      if (id != null) _toggle(id);
      return .handled;
    }
    final delta = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    if (delta == 0 || event is KeyUpEvent || widget.rows.isEmpty) {
      return KeyEventResult.ignored;
    }
    final index = widget.rows.indexWhere((row) => row.id == current);
    final next = index < 0
        ? (delta > 0 ? 0 : widget.rows.length - 1)
        : (index + delta).clamp(0, widget.rows.length - 1);
    final id = widget.rows[next].id;
    if (multi) {
      if (busy) return .handled;
      setState(() => _cursor = id);
      if (HardwareKeyboard.instance.isShiftPressed) {
        _extendTo(id);
      } else {
        _anchor = id;
        _rangeBase = null;
      }
      _revealActive();
    } else {
      _select(id, reveal: true);
    }
    if (next == widget.rows.length - 1 && widget.more) widget.loadMore?.call();
    return KeyEventResult.handled;
  }

  Widget _listHeader(BuildContext context) {
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final count = widget.totalCount ?? widget.rows.length;
    final active = widget.filterName != null;
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 10, 0),
        child: Row(
          spacing: 2,
          children: [
            if (multi) ...[
              Expanded(
                child: Text(
                  t.desktop.selectedCount(count: widget.selection.length),
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: typography.bodyMedium.emphasized.text,
                ),
              ),
              MButton(
                label: t.desktop.selectAll,
                variant: .plain,
                onPressed: _selectAll,
              ),
              MButton(
                label: t.desktop.done,
                variant: .tonal,
                onPressed: busy ? null : _endMulti,
              ),
            ] else ...[
              Text(
                t.desktop.diaries,
                style: typography.titleMedium.emphasized.text,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  t.diary.timelineMonthCount(count: count),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.bodySmall.textMuted.tabular,
                ),
              ),
              if (MediaQuery.sizeOf(context).width >= detailsBreakpoint) ...[
                MIconButton(
                  size: .sm,
                  icon: const Icon(LucideIcons.waypoints, size: 16),
                  tooltip: t.diary.knowledgeGraph,
                  shortcut: MKeys.primary(
                    LogicalKeyboardKey.keyG,
                    platform: theme.platform,
                  ),
                  onPressed: () => DesktopScope.of(context).showGraph(),
                ),
                if (widget.rows.isNotEmpty)
                  MIconButton(
                    size: .sm,
                    icon: const Icon(LucideIcons.listChecks, size: 16),
                    tooltip: t.desktop.multiSelect,
                    onPressed: widget.onSelect == null ? null : _startMulti,
                  ),
              ],
              Builder(
                builder: (anchor) => MIconButton(
                  size: .sm,
                  tone: active ? .selected : .plain,
                  foregroundColor: active ? colors.text : colors.textMuted,
                  tooltip: t.desktop.sortAndFilter,
                  icon: const Icon(LucideIcons.listFilter, size: 16),
                  onPressed: widget.onOpenSortFilter == null
                      ? null
                      : () => widget.onOpenSortFilter!(anchor),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _copyLink(String id) async {
    await Clipboard.setData(ClipboardData(text: 'moodiary://diary/$id'));
    if (mounted) toast.success(message: context.l10n.common.copied);
  }

  Widget _listRow(BuildContext context, DiaryListRow row, String? activeId) {
    final t = context.l10n;
    final theme = context.theme;
    final platform = theme.platform;
    final isSelected = !multi && (row.id.isEmpty || row.id == activeId);
    final checked = multi && widget.selection.contains(row.id);
    final pending = row.id.isEmpty;
    void open() {
      _focus.requestFocus();
      if (pending) return;
      if (multi) {
        _toggle(row.id);
        return;
      }
      if (!isSelected) _select(row.id);
    }

    return Builder(
      builder: (rowContext) {
        final contextMenu = <MMenuEntry<String>>[
          MMenuEntry(
            value: 'link',
            label: t.desktop.copyLink,
            icon: LucideIcons.link,
            shortcut: MKeys.primary(
              LogicalKeyboardKey.keyC,
              shift: true,
              platform: platform,
            ),
            onSelected: () => _copyLink(row.id),
          ),
          MMenuEntry(
            value: 'export',
            label: t.desktop.exportDiary,
            icon: LucideIcons.share,
            onSelected: () => widget.onExportDiary?.call(rowContext, row.id),
          ),
          const MMenuDivider(),
          MMenuEntry(
            value: 'move',
            label: t.desktop.moveCategory,
            icon: LucideIcons.folderInput,
            submenu: [
              for (final c in [...widget.categories, null])
                MMenuEntry(
                  value: c?.id ?? '',
                  label: c?.categoryName ?? t.editor.noCategory,
                  onSelected: () => unawaited(
                    _switch(() => widget.onMove?.call(row.id, c?.id)),
                  ),
                ),
            ],
          ),
          MMenuEntry(
            value: 'multi',
            label: t.desktop.multiSelect,
            icon: LucideIcons.listChecks,
            onSelected: () => _startMulti(row.id),
          ),
          const MMenuDivider(),
          MMenuEntry(
            value: 'delete',
            label: t.desktop.recycleDiary,
            icon: LucideIcons.trash2,
            shortcut: SingleActivator(
              platform == TargetPlatform.macOS
                  ? LogicalKeyboardKey.backspace
                  : LogicalKeyboardKey.delete,
            ),
            isDestructive: true,
            onSelected: () => _delete(row.id),
          ),
        ];
        return DesktopDiaryTile(
          row: row,
          selected: isSelected,
          checked: checked,
          multi: multi,
          onTap: open,
          entries: contextMenu,
          activeKey: (multi ? _cursor == row.id : isSelected)
              ? _activeRow
              : null,
          cards: widget.cards && !multi,
        );
      },
    );
  }

  Widget _summary() => _SelectionSummary(
    key: ObjectKey(widget.selection),
    ids: widget.selection,
    categories: widget.categories,
    loaded: _selectionRows,
    move: _moveMany,
    tags: _tagMany,
    enabled: _selectionReady,
    delete: widget.deleteMany == null ? null : _deleteMany,
    export: () => exportDesktopDiaries(context, widget.selection),
  );

  Widget _list() {
    final t = context.l10n;
    final typography = context.theme.typography;
    final rows = widget.rows;
    final id = currentId;
    final pending =
        draft &&
        !(widget.draftSaved?.call() ?? false) &&
        !rows.any((row) => row.id == id);
    final monthCounts = <int, int>{};
    int key(DateTime time) => time.year * 12 + time.month;
    if (widget.grouped) {
      if (widget.dailyCounts case final days? when widget.more) {
        for (final day in days.entries) {
          monthCounts.update(
            key(day.key),
            (n) => n + day.value.count,
            ifAbsent: () => day.value.count,
          );
        }
      }
      // Modified-time ordering can interleave months, so any loaded
      // month may still have entries beyond the current page.
      if (!widget.more) {
        for (final row in rows) {
          monthCounts.update(key(row.time), (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }
    final visibleRows = [
      if (pending)
        DiaryListRow(
          id: '',
          title: t.desktop.draftTitle,
          time: DateTime.now(),
          excerpt: t.desktop.draftWaiting,
        ),
      ...rows,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _listHeader(context),
        if (widget.filterName case final name?)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: [
                Flexible(
                  child: MChip(
                    label: name,
                    selected: true,
                    leading: widget.filterCategory == null
                        ? null
                        : DesktopCategoryMark(widget.filterCategory!, size: 6),
                    onRemove: widget.clearFilter,
                    removeTooltip: t.diary.graphClearFilter,
                  ),
                ),
                if (rows.isNotEmpty) ...[
                  const Spacer(),
                  MButton(
                    label: t.desktop.clear,
                    variant: .plain,
                    onPressed: widget.clearFilter,
                  ),
                ],
              ],
            ),
          ),

        Expanded(
          child: visibleRows.isEmpty && widget.more && !widget.loading
              ? Center(
                  child: MButton(
                    label: t.common.retry,
                    onPressed: widget.loadMore,
                  ),
                )
              : visibleRows.isEmpty &&
                    !widget.loading &&
                    widget.filterName != null &&
                    widget.empty != t.common.loadFailed
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 72),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.listFilter,
                          size: 24,
                          color: context.theme.colors.textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          t.diary.managerEmpty,
                          style: typography.bodyMedium.emphasized.text,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t.desktop.filterEmpty(name: widget.filterName!),
                          style: typography.bodySmall.textMuted,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        MButton(
                          label: t.diary.graphClearFilter,
                          variant: .tonal,
                          onPressed: widget.clearFilter,
                        ),
                      ],
                    ),
                  ),
                )
              : visibleRows.isEmpty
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
                      itemCount: visibleRows.length + (widget.more ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == visibleRows.length) {
                          return MButton(
                            label: t.common.more,
                            onPressed: widget.loadMore,
                            variant: .plain,
                          );
                        }
                        final row = visibleRows[index];
                        final prev = index == 0
                            ? null
                            : visibleRows[index - 1].time;
                        final showMonth =
                            prev?.year != row.time.year ||
                            prev?.month != row.time.month;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (widget.grouped && showMonth)
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  10,
                                  index == 0 ? 4 : 10,
                                  10,
                                  4,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        formatDesktopMonthGroup(
                                          context,
                                          row.time,
                                        ),
                                        style: typography
                                            .labelSmall
                                            .textMuted
                                            .tabular,
                                      ),
                                    ),
                                    if (monthCounts[key(row.time)]
                                        case final count?)
                                      Text(
                                        t.diary.timelineMonthCount(
                                          count: count,
                                        ),
                                        style: typography
                                            .labelSmall
                                            .textMuted
                                            .tabular,
                                      ),
                                  ],
                                ),
                              ),
                            _listRow(context, row, id),
                          ],
                        );
                      },
                    ),
                  ),
                ),
        ),
        if (multi)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              t.desktop.diarySelectionHint(
                shift: context.theme.platform == TargetPlatform.macOS
                    ? '⇧'
                    : LogicalKeyboardKey.shift.keyLabel,
                key: MKeys.label(
                  MKeys.primary(
                    LogicalKeyboardKey.keyA,
                    platform: context.theme.platform,
                  ),
                  platform: context.theme.platform,
                ),
              ),
              style: typography.bodySmall.textMuted,
              textAlign: .center,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isFirstUseEmpty && !hasSelection && !multi) {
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
            final narrow = MediaQuery.sizeOf(context).width < detailsBreakpoint;
            final minList = narrow || box.maxWidth < 900 ? 264.0 : 280.0;
            final minDetail =
                !narrow &&
                    !multi &&
                    hasSelection &&
                    show &&
                    box.maxWidth >= minList + 620
                ? 620.0
                : 400.0;
            final compact = !MListDetail.fitsWidth(
              box.maxWidth,
              minListWidth: minList,
              minDetailWidth: minDetail,
            );
            final id = currentId;
            final platform = context.theme.platform;
            return CallbackShortcuts(
              bindings: {
                if (multi) ...{
                  MKeys.primary(LogicalKeyboardKey.keyA, platform: platform):
                      _selectAll,
                  const SingleActivator(LogicalKeyboardKey.escape): () {
                    if (!busy) _endMulti();
                  },
                },
                MKeys.primary(
                  LogicalKeyboardKey.keyG,
                  platform: platform,
                ): () => DesktopScope.of(context)
                    .showGraph(),
                if (id != null &&
                    !multi &&
                    (!draft || widget.rows.any((r) => r.id == id))) ...{
                  MKeys.primary(
                    LogicalKeyboardKey.keyC,
                    shift: true,
                    platform: platform,
                  ): () =>
                      _copyLink(id),
                },
              },
              child: AbsorbPointer(
                absorbing: busy,
                child: MListDetail(
                  hideList:
                      !multi &&
                      hasSelection &&
                      !compact &&
                      _nav?.listHidden == true,
                  minListWidth: minList,
                  listWidth: narrow ? 264 : width.get(),
                  defaultListWidth: narrow ? 264 : 300,
                  maxListWidth: 380,
                  onListWidthChanged: narrow ? null : width.set,
                  minDetailWidth: minDetail,
                  singlePane: !multi && hasSelection ? .detail : .list,
                  list: compact && multi
                      ? Column(
                          children: [
                            Expanded(child: _list()),
                            SizedBox(height: 220, child: _summary()),
                          ],
                        )
                      : _list(),
                  detail: multi
                      ? (compact ? const SizedBox.shrink() : _summary())
                      : Column(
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
                                      onNewDiary: () =>
                                          _select(null, create: true),
                                    ),
                            ),
                          ],
                        ),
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
        padding: const EdgeInsets.fromLTRB(48, 0, 48, 80),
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
              style: typography.titleMedium.emphasized.text,
            ),
            const SizedBox(height: 4),
            Text(
              statsParts.join(' · '),
              textAlign: TextAlign.center,
              style: typography.bodyMedium.textMuted,
            ),
            const SizedBox(height: 20),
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

    String? path;
    try {
      path = PlatformService.get().applicationSupportPath;
    } catch (_) {
      // Storage may not have been initialized in a standalone shell.
    }
    final directory = path;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 24),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.bookOpen,
                      size: 32,
                      color: colors.textMuted,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      t.desktop.emptyTitle,
                      textAlign: TextAlign.center,
                      style: typography.titleLarge.emphasized.text,
                    ),
                    const SizedBox(height: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Text(
                        t.desktop.emptySubtitle,
                        textAlign: TextAlign.center,
                        style: typography.bodyMedium.textMuted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _PrimaryNewDiaryButton(onPressed: onNewDiary, first: true),
                    const SizedBox(height: 32),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: MListGroup(
                        showLeadingIcons: true,
                        dividerIndent: MListTile.leadingTextInsetOf(context),
                        children: [
                          MListHeader(
                            title: t.desktop.emptyAlreadyHaveDiaries,
                            trailing:
                                onImportMarkdown != null &&
                                    MediaQuery.sizeOf(context).width >= 800
                                ? Text(
                                    t.desktop.dropHint,
                                    style: typography.bodySmall.textMuted,
                                  )
                                : null,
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
            ),
          ),
          if (directory != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  spacing: 16,
                  children: [
                    Expanded(
                      child: DataLocation(
                        directory: directory,
                        label: t.desktop.dataDirectory(path: directory),
                      ),
                    ),
                    MButton(
                      variant: .plain,
                      size: .sm,
                      icon: const Icon(LucideIcons.lock, size: 14),
                      label: t.desktop.setLock,
                      onPressed: () =>
                          DesktopScope.of(context)
                              .settings(DesktopSettingsView.privacy),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PrimaryNewDiaryButton extends StatelessWidget {
  const _PrimaryNewDiaryButton({required this.onPressed, this.first = false});
  final bool first;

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
                first
                    ? context.l10n.desktop.firstDiary
                    : context.l10n.app.homePageAddDiaryButton,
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

String diaryMetadataLine(BuildContext context, DiaryListRow row) {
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

class DesktopDiaryTile extends StatefulWidget {
  const DesktopDiaryTile({
    super.key,
    required this.row,
    required this.onTap,
    this.selected = false,
    this.multi = false,
    this.checked = false,
    this.entries = const [],
    this.cards = false,
    this.activeKey,
    this.date,
    this.lines = 1,
    this.query = '',
    this.spacing = 3,
    this.coverHeight,
    this.thumbnail,
    this.leadingMood = false,
    this.hoverAction,
    this.metadata,
  });
  final DiaryListRow row;
  final VoidCallback onTap;
  final bool selected, multi, checked, cards;
  final List<MMenuEntry<String>> entries;
  final Key? activeKey;
  final String? date, metadata;
  final int lines;
  final String query;
  final double spacing;
  final double? coverHeight, thumbnail;
  final bool leadingMood;
  final Widget? hoverAction;
  @override
  State<DesktopDiaryTile> createState() => _DesktopDiaryTileState();
}

class _DesktopDiaryTileState extends State<DesktopDiaryTile> {
  bool targeted = false, hovered = false;
  @override
  Widget build(BuildContext context) {
    final row = widget.row,
        isSelected = widget.selected,
        checked = widget.checked,
        multi = widget.multi,
        open = widget.onTap,
        contextMenu = widget.entries;
    final t = context.l10n,
        theme = context.theme,
        colors = theme.colors,
        typography = theme.typography;
    final showMore = contextMenu.isNotEmpty && !multi && (targeted || hovered);
    final pending = row.id.isEmpty;
    final title = row.title.trim().split('\n').first;
    final meta = widget.metadata ?? diaryMetadataLine(context, row);
    final rowRadius = theme.containerBorderRadius(.group);

    Future<void> menu([Offset? position]) async {
      setState(() => targeted = true);
      try {
        if (position == null) {
          await MMenu.show(context, entries: contextMenu, alignEnd: true);
        } else {
          await MMenu.showAt(context, position, entries: contextMenu);
        }
      } finally {
        if (mounted) setState(() => targeted = false);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: MouseRegion(
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) {
          if (mounted && hovered) setState(() => hovered = false);
        },
        child: Semantics(
          button: true,
          selected: multi ? checked : isSelected,
          child: MInkWell(
            key: widget.activeKey ?? ValueKey(row.id),
            semanticButton: false,
            focusIndicator: .ring,
            borderRadius: rowRadius,
            backgroundColor: multi && widget.activeKey != null && !checked
                ? colors.fill
                : isSelected
                ? colors.selected
                : checked
                ? colors.fillHover
                : targeted
                ? colors.fill
                : widget.cards
                ? colors.fillSubtle
                : MColors.transparent,
            hoverColor: isSelected
                ? colors.selected
                : checked
                ? colors.fillHover
                : colors.fill,
            pressedColor: isSelected ? colors.selected : colors.fillHover,
            onTap: open,
            onSecondaryTapAt: pending || multi || contextMenu.isEmpty
                ? null
                : menu,
            onLongPressStart: pending || multi || contextMenu.isEmpty
                ? null
                : (d) => menu(d.globalPosition),
            child: Row(
              children: [
                if (multi && !pending)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: MSelectMark(selected: checked),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: widget.spacing,
                      children: [
                        if (row.cover case final cover?
                            when widget.cards || widget.coverHeight != null)
                          SizedBox(
                            height: widget.coverHeight ?? 116,
                            child: DesktopDiaryCover(cover, radius: rowRadius),
                          ),
                        SizedBox(
                          height: 22,
                          child: Row(
                            spacing: 6,
                            children: [
                              if (widget.leadingMood && row.mood != null)
                                MoodGlyph(mood: row.mood!, size: 14),
                              Expanded(
                                child: DiaryMatchText(
                                  title.isEmpty ? t.common.untitled : title,
                                  query: widget.query,
                                  style: typography.bodyMedium.emphasized.text,
                                ),
                              ),
                              if (showMore &&
                                  !pending &&
                                  widget.hoverAction != null)
                                widget.hoverAction!,
                              if (showMore && !pending)
                                MIconButton(
                                  diameter: 22,
                                  tooltip: t.common.more,
                                  icon: const Icon(
                                    LucideIcons.ellipsis,
                                    size: 14,
                                  ),
                                  onPressed: menu,
                                )
                              else
                                Text(
                                  pending
                                      ? t.insights.today
                                      : widget.date ??
                                            formatDesktopRowDate(row.time),
                                  style: typography.bodySmall.textMuted.tabular,
                                ),
                            ],
                          ),
                        ),
                        if (row.excerpt.isNotEmpty)
                          DiaryMatchText(
                            row.excerpt,
                            query: widget.query,
                            maxLines: widget.lines,
                            style: typography.bodySmall.textMuted,
                          ),
                        if (!widget.leadingMood &&
                            (row.mood != null || meta.isNotEmpty))
                          Row(
                            spacing: 6,
                            children: [
                              if (row.mood case final mood?)
                                MoodGlyph(mood: mood, size: 14),
                              if (meta.isNotEmpty)
                                Expanded(
                                  child: DiaryMatchText(
                                    meta,
                                    query: widget.query,
                                    style: typography.bodySmall.textMuted,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                if (row.cover case final cover? when widget.thumbnail != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: SizedBox.square(
                      dimension: widget.thumbnail,
                      child: DesktopDiaryCover(
                        cover,
                        radius: MuiRadius.inside(rowRadius, 2),
                        cacheWidth: 128,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DesktopDiaryCover extends StatelessWidget {
  const DesktopDiaryCover(
    this.cover, {
    super.key,
    required this.radius,
    this.cacheWidth = 560,
  });
  final DiaryVisualMedia cover;
  final BorderRadius radius;
  final int cacheWidth;
  @override
  Widget build(BuildContext context) => MClip(
    borderRadius: radius,
    child: Image.file(
      File(
        AppFiles.getRealPath(cover.isVideo ? 'thumbnail' : 'image', cover.name),
      ),
      cacheWidth: cacheWidth,
      fit: .cover,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    ),
  );
}

class DiaryMatchText extends StatelessWidget {
  const DiaryMatchText(
    this.text, {
    super.key,
    required this.query,
    required this.style,
    this.maxLines = 1,
  });
  final String text, query;
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    if (query.isEmpty && !text.contains(searchHitStart)) {
      return Text(text, style: style, maxLines: maxLines, overflow: .ellipsis);
    }
    final match = style.copyWith(
      backgroundColor: context.theme.colors.accentSoft,
      color: context.theme.colors.onAccentSoft,
    );
    final spans = <TextSpan>[];
    if (text.contains(searchHitStart)) {
      for (final (part, hit) in splitSearchHighlight(text)) {
        spans.add(TextSpan(text: part, style: hit ? match : null));
      }
    } else {
      var start = 0;
      for (final hit in RegExp(
        RegExp.escape(query),
        caseSensitive: false,
      ).allMatches(text)) {
        spans.add(TextSpan(text: text.substring(start, hit.start)));
        spans.add(TextSpan(text: hit[0], style: match));
        start = hit.end;
      }
      spans.add(TextSpan(text: text.substring(start)));
    }
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      maxLines: maxLines,
      overflow: .ellipsis,
    );
  }
}
