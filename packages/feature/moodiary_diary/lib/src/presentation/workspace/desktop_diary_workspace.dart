import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderSliverList;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart'
    show
        EditControllerProvider,
        editControllerProvider,
        TagPickerSheet,
        TagSelection;
import 'package:moodiary_files/moodiary_files.dart' show AppFiles, WriteScope;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../widget/diary_match_text.dart';

part 'desktop_diary_selection_summary.dart';
part 'desktop_diary_tile.dart';

class DesktopDiaryWorkspace extends ConsumerStatefulWidget {
  const DesktopDiaryWorkspace({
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
  ConsumerState<DesktopDiaryWorkspace> createState() =>
      _DesktopDiaryWorkspaceState();
}

class _DesktopDiaryWorkspaceState extends ConsumerState<DesktopDiaryWorkspace> {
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
      await commit(_placeDraft());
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
      DesktopDiaryHostScope.maybeOf(context)?.setDiariesEmpty(empty);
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
      DesktopDiaryHostScope.maybeOf(context)?.setHasSelectedDiary(selected);
    });
  }

  Future<DiaryBatchResult> _delete(
    DiaryControllerProvider provider,
    Set<String> ids,
  ) async {
    final repo = ref.read(diaryRepositoryProvider);
    final overlay = Navigator.of(context).overlay!.context;
    final undo = context.l10n.common.undo;
    final moved = await ref.read(provider.notifier).softDeleteByIds(ids);
    final result = _batchResult(ids, moved);
    if (!mounted) return result;
    // The offstage list's watched selection may be paused between deletions.
    final selection = ref.read(diarySelectionProvider);
    if (moved.any(selection.contains)) {
      ref
          .read(diarySelectionProvider.notifier)
          .selectAll(selection.difference(result.applied));
    }
    if (!overlay.mounted) return result;
    showRecycleResult(overlay, repo, moved, ids.length, undo);
    return result;
  }

  Future<void> _restoreBackup() =>
      DesktopDiaryHostScope.of(context).restore(context, ref);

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
    var sort = ref.read(kvValueProvider(MoodiaryKVs.homeSortMode));
    var filter = ref.read(homeDiaryFilterProvider);
    final categories = ref.read(orderedCategoriesProvider).value ?? const [];
    final counts = ref.read(categoryDiaryCountsProvider).value;
    await MMenu.showBuilder<void>(
      anchor,
      alignEnd: true,
      builder: (menuContext, rebuild) {
        MMenuEntry<void> option(
          String label,
          bool selected,
          VoidCallback apply, {
          int? count,
        }) => MMenuEntry<void>(
          value: null,
          label: label,
          selected: selected,
          trailingText: count?.toString(),
          closeOnSelect: false,
          onSelected: () {
            if (selected || !mounted) return;
            apply();
            rebuild();
          },
        );
        MMenuEntry<void> category(String label, DiaryFilter next, int? count) =>
            option(label, filter == next, () {
              filter = next;
              ref.read(homeDiaryFilterProvider.notifier).select(next);
            }, count: count);
        return [
          MMenuHeader(menuContext.l10n.diary.listView),
          option(
            menuContext.l10n.diary.compactList,
            !_cards,
            () => setState(() => _cards = false),
          ),
          option(
            menuContext.l10n.diary.photoCards,
            _cards,
            () => setState(() => _cards = true),
          ),
          const MMenuDivider(),
          MMenuHeader(menuContext.l10n.diary.sortTitle),
          for (final item in DiarySort.values)
            option(
              switch (item) {
                .timeDesc => menuContext.l10n.diary.sortNewestFirst,
                .timeAsc => menuContext.l10n.diary.sortOldestFirst,
                .lastModifiedDesc => menuContext.l10n.diary.sortModifiedFirst,
              },
              sort == item.number,
              () {
                sort = item.number;
                MoodiaryKVs.homeSortMode.set(sort);
              },
            ),
          const MMenuDivider(),
          MMenuHeader(menuContext.l10n.diary.grouping),
          option(
            menuContext.l10n.diary.groupByMonth,
            _grouped,
            () => setState(() => _grouped = true),
          ),
          option(
            menuContext.l10n.diary.ungroup,
            !_grouped,
            () => setState(() => _grouped = false),
          ),
          const MMenuDivider(),
          MMenuHeader(menuContext.l10n.common.category),
          category(
            menuContext.l10n.diary.categoryAllDiary,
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
            menuContext.l10n.diary.categoryNoCategory,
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
      for (final diary in page.value?.items ?? const <DiarySummary>[])
        DiaryListRow.fromSummary(diary, places[diary.placeId]?.name),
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
    return DesktopDiaryPanes(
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
      loadMoreFailed: page.value?.loadMoreError != null,
      loadMore: ({count}) =>
          unawaited(ref.read(provider.notifier).loadMore(count: count)),
      flush: ref.read(openDiaryRegistryProvider).flushPendingEdits,
      delete: (id) async => (await _delete(provider, {id})).applied.isNotEmpty,
      onSelectionChanged: _onSelectionChanged,
      onOpenSortFilter: _openSortFilterMenu,
      onExportDiary: (anchor, id) =>
          unawaited(ref.read(diaryShareHandlerProvider)(anchor, id)),
      onSyncCloud: () =>
          DesktopDiaryHostScope.maybeOf(context)
              ?.settings(BackupSyncRoute.path),
      onLanReceive: () =>
          DesktopDiaryHostScope.of(context).settings(LanReceiveRoute.path),
      onRestoreBackup: () => unawaited(_restoreBackup()),
      onImportMarkdown: () =>
          DesktopDiaryHostScope.of(context).settings(ImportMarkdownRoute.path),
      detail: (id, open) => DesktopDiaryPage(
        key: ValueKey(id),
        diaryId: id,
        initialCategoryId: id == null ? _draftCategory : null,
        onOpenDiary: open,
      ),
    );
  }
}

class DesktopDiaryPanes extends ConsumerStatefulWidget {
  const DesktopDiaryPanes({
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
    this.loadMoreFailed = false,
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
  final Future<DiaryBatchResult> Function(Set<String>)? deleteMany;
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
  final bool loading, more, loadMoreFailed;
  final void Function({int? count})? loadMore;
  final ValueChanged<bool>? onSelectionChanged;
  final ValueChanged<BuildContext>? onOpenSortFilter;
  final void Function(BuildContext anchor, String id)? onExportDiary;
  final VoidCallback? onSyncCloud;
  final VoidCallback? onLanReceive;
  final VoidCallback? onRestoreBackup;
  final VoidCallback? onImportMarkdown;

  @override
  ConsumerState<DesktopDiaryPanes> createState() => _DesktopDiaryPanesState();
}

class _IncompleteRecycle implements Exception {
  const _IncompleteRecycle();
}

class _DesktopDiaryPanesState extends ConsumerState<DesktopDiaryPanes> {
  final _focus = FocusNode();
  final _activeRow = GlobalKey();
  final _sliver = GlobalKey();
  late String? _revealId = widget.openId;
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

  DesktopDiaryWorkspaceHost? _nav;
  VoidCallback? _unregister;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host = DesktopDiaryHostScope.watch(context);
    if (identical(host, _nav)) return;
    _unregister?.call();
    _nav = host;
    _unregister = host?.entries.register((
      recycleCurrent: _recycleCurrent,
      recycleEntry: _delete,
      selectAll: _selectAll,
      guardPlaceChange: _guardPlaceChange,
    ));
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
      // Wait for DesktopDiaryPage to subscribe again before dropping the last listener.
      WidgetsBinding.instance.addPostFrameCallback((_) => release());
    }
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
        // Keep the blank editor state alive while the summary replaces DesktopDiaryPage.
        _releaseDraft ??= widget.retainDraft?.call();
      }
      widget.clearSelection?.call();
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

  bool _selectAll() {
    if (!multi) return false;
    if (!busy) {
      _rangeBase = null;
      widget.replaceSelection?.call(widget.rows.map((row) => row.id));
    }
    return true;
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
      await WriteScope.run(context, () async {
        final value = await resolve(choice);
        if (value == null) return;
        final applied = <String>[];
        try {
          for (final id in ids) {
            if (!mounted) throw StateError('Batch interrupted');
            await update(id, value);
            applied.add(id);
          }
        } finally {
          _finishBatch(_batchResult(ids, applied));
        }
      });
    });
  }

  void _finishBatch(DiaryBatchResult result) {
    if (!mounted || !multi) return;
    if (result.remaining.isEmpty) {
      _endMulti();
    } else {
      widget.replaceSelection?.call(result.remaining);
    }
  }

  Future<void> _recycle(Future<void> Function() action) => _switch(() async {
    try {
      await WriteScope.run(context, action);
    } on _IncompleteRecycle {
      // The recycle result already reports how many entries moved.
    }
  });

  void _deleteMany() {
    if (busy || !_selectionReady || widget.deleteMany == null) return;
    final ids = widget.selection;
    unawaited(
      _recycle(() async {
        if (ids != widget.selection ||
            !_selectionReady ||
            !await _loadSelection()) {
          return;
        }
        final current = currentId;
        final result = await widget.deleteMany!(ids);
        if (mounted && result.applied.contains(current)) {
          setState(() {
            selected = null;
            draft = false;
          });
          widget.onSelectionChanged?.call(false);
        }
        _finishBatch(result);
        if (result.remaining.isNotEmpty) throw const _IncompleteRecycle();
      }),
    );
  }

  bool get hasSelection => draft || selected != null;

  @override
  void initState() {
    super.initState();
    widget.onSelectionChanged?.call(hasSelection);
  }

  @override
  void didUpdateWidget(DesktopDiaryPanes oldWidget) {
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
      if (!widget.filter.isAll) _revealId = null;
      _checkFilteredSelection = !widget.filter.isAll && hasSelection;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (multi) _endMulti();
        if (_revealId == null && _scroll.hasClients) {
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
    _unregister?.call();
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
    if (!multi && !create && !draft && selected == id) {
      if (reveal) setState(() => _revealId = id);
      return;
    }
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
        } else if (create) {
          widget.resetDraft?.call();
        }
        if (create) widget.prepareDraft?.call();
        setState(() {
          selected = id;
          draft = create;
          _revealId = reveal ? id : null;
        });
        widget.onSelectionChanged?.call(hasSelection);
      }),
    );
  }

  void _revealActive(String id, {bool estimate = true}) {
    if (!mounted || id != (multi ? _cursor : currentId)) return;
    final row = _activeRow.currentContext;
    if (row != null) {
      Scrollable.ensureVisible(row, alignmentPolicy: .keepVisibleAtEnd);
      Scrollable.ensureVisible(row, alignmentPolicy: .keepVisibleAtStart);
      return;
    }

    final index = widget.rows.indexWhere((row) => row.id == id);
    if (index < 0) {
      if (widget.more && !widget.loadMoreFailed) {
        _revealId = id;
        widget.loadMore?.call(count: 500);
      }
      return;
    }

    final list =
        _sliver.currentContext?.findRenderObject() as RenderSliverList?;
    if (list == null) {
      _revealId = id;
      return;
    }
    // Estimate once, then step by viewport for variable-height rows.
    final position = _scroll.position;
    final forward = index > list.indexOf(list.lastChild!);
    final step = forward
        ? position.viewportDimension
        : -position.viewportDimension;
    final next = estimate
        ? position.maxScrollExtent * index / widget.rows.length
        : (position.pixels + step).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          );
    if (!estimate && next == position.pixels) return;
    _scroll.jumpTo(next);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _revealActive(id, estimate: false),
    );
  }

  void _delete(String id) => unawaited(
    _recycle(() async {
      final current = draft ? widget.draftId?.call() : selected;
      if (!await widget.delete(id)) throw const _IncompleteRecycle();
      if (!mounted) return;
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
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.backspace ||
            event.logicalKey == LogicalKeyboardKey.delete)) {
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
      _revealId = id;
    } else {
      _select(id, reveal: true);
    }
    if (next == widget.rows.length - 1 && widget.more) widget.loadMore?.call();
    return KeyEventResult.handled;
  }

  Widget _listHeader(BuildContext context, {required bool canHideList}) {
    final theme = context.theme;
    final count = widget.totalCount ?? widget.rows.length;
    final active = widget.filterName != null;
    if (multi) {
      return DesktopPaneHeader(
        title: context.l10n.diary.selectedCount(count: widget.selection.length),
        actions: [
          MButton(
            label: context.l10n.common.selectAll,
            variant: .plain,
            onPressed: _selectAll,
          ),
          MButton(
            label: context.l10n.common.done,
            variant: .tonal,
            onPressed: busy ? null : _endMulti,
          ),
        ],
      );
    }
    return DesktopPaneHeader(
      title: context.l10n.diary.diaries,
      secondary: count > 0
          ? context.l10n.diary.timelineMonthCount(count: count)
          : null,
      actions: [
        MIconButton(
          size: .sm,
          icon: const Icon(LucideIcons.waypoints),
          tooltip: context.l10n.diary.knowledgeGraph,
          shortcut: MKeys.primary(
            LogicalKeyboardKey.keyG,
            platform: theme.platform,
          ),
          onPressed: () => DesktopDiaryHostScope.of(context).showGraph(),
        ),
        MIconButton(
          size: .sm,
          icon: const Icon(LucideIcons.listChecks),
          tooltip: context.l10n.diary.multiSelect,
          onPressed: widget.onSelect == null || widget.rows.isEmpty
              ? null
              : _startMulti,
        ),
        Builder(
          builder: (anchor) => MIconButton(
            size: .sm,
            tone: active ? .selected : .plain,
            tooltip: context.l10n.diary.sortAndFilter,
            icon: const Icon(LucideIcons.listFilter),
            onPressed: widget.onOpenSortFilter == null
                ? null
                : () => widget.onOpenSortFilter!(anchor),
          ),
        ),
        if (_nav != null)
          MIconButton(
            size: .sm,
            tooltip: context.l10n.diary.hideList,
            shortcut: MKeys.primary(
              LogicalKeyboardKey.backslash,
              platform: theme.platform,
            ),
            icon: const Icon(LucideIcons.panelLeftClose),
            onPressed: canHideList ? _nav!.toggleList : null,
          ),
      ],
    );
  }

  Future<void> _copyLink(String id) async {
    await Clipboard.setData(ClipboardData(text: 'moodiary://diary/$id'));
    if (mounted) toast.success(message: context.l10n.common.copied);
  }

  Widget _listRow(BuildContext context, DiaryListRow row, String? activeId) {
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
            label: context.l10n.diary.copyLink,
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
            label: context.l10n.diary.exportDiary,
            icon: LucideIcons.share,
            onSelected: () => widget.onExportDiary?.call(rowContext, row.id),
          ),
          const MMenuDivider(),
          MMenuEntry(
            value: 'move',
            label: context.l10n.diary.moveCategory,
            icon: LucideIcons.folderInput,
            submenu: [
              for (final c in [...widget.categories, null])
                MMenuEntry(
                  value: c?.id ?? '',
                  label: c?.categoryName ?? context.l10n.editor.noCategory,
                  onSelected: () => unawaited(
                    _switch(() => widget.onMove?.call(row.id, c?.id)),
                  ),
                ),
            ],
          ),
          MMenuEntry(
            value: 'multi',
            label: context.l10n.diary.multiSelect,
            icon: LucideIcons.listChecks,
            onSelected: () => _startMulti(row.id),
          ),
          const MMenuDivider(),
          MMenuEntry(
            value: 'delete',
            label: context.l10n.diary.recycleDiary,
            icon: LucideIcons.trash2,
            shortcut: SingleActivator(
              platform == TargetPlatform.windows
                  ? LogicalKeyboardKey.delete
                  : LogicalKeyboardKey.backspace,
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
          cards: widget.cards,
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
    export: () =>
        DesktopDiaryHostScope.of(context)
            .exportDiaries(context, ref, widget.selection),
  );

  Widget _list({required bool canHideList}) {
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
      // Modified-time order interleaves months, so any month may be incomplete.
      if (!widget.more) {
        for (final row in rows) {
          monthCounts.update(key(row.time), (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }
    if (_revealId case final target? when !widget.loading) {
      _revealId = null;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revealActive(target),
      );
    }
    final visibleRows = [
      if (pending)
        DiaryListRow(
          id: '',
          title: context.l10n.diary.draftTitle,
          time: DateTime.now(),
          excerpt: context.l10n.diary.draftWaiting,
        ),
      ...rows,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _listHeader(context, canHideList: canHideList),
        if (widget.filterName case final name?)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: MChip(
                label: name,
                selected: true,
                leading: widget.filterCategory == null
                    ? null
                    : DesktopCategoryMark(widget.filterCategory!, size: 6),
                onRemove: widget.clearFilter,
                removeTooltip: context.l10n.diary.graphClearFilter,
              ),
            ),
          ),

        Expanded(
          child: visibleRows.isEmpty && widget.more && !widget.loading
              ? Center(
                  child: MButton(
                    label: context.l10n.common.retry,
                    onPressed: widget.loadMore,
                  ),
                )
              : visibleRows.isEmpty &&
                    !widget.loading &&
                    widget.filterName != null &&
                    widget.empty != context.l10n.common.loadFailed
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
                          context.l10n.diary.managerEmpty,
                          style: typography.bodyMedium.emphasized.text,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.l10n.diary.filterEmpty(
                            name: widget.filterName!,
                          ),
                          style: typography.bodySmall.textMuted,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        MButton(
                          label: context.l10n.diary.graphClearFilter,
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
                    child: CustomScrollView(
                      controller: _scroll,
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                          sliver: SliverList.builder(
                            key: _sliver,
                            itemCount:
                                visibleRows.length + (widget.more ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == visibleRows.length) {
                                return MButton(
                                  label: context.l10n.common.more,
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
                                        8,
                                        index == 0 ? 4 : 10,
                                        8,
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
                                              context.l10n.diary
                                                  .timelineMonthCount(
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
                      ],
                    ),
                  ),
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
    final show = ref.watch(kvValueProvider(visible));
    final listWidth = ref.watch(kvValueProvider(width));
    return LayoutBuilder(
      builder: (context, box) {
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
        final canHideList = !multi && hasSelection && !compact;
        if (_nav != null && _nav!.canToggleDiaryList != canHideList) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _nav?.setCanToggleDiaryList(canHideList);
          });
        }
        final id = currentId;
        final platform = context.theme.platform;
        return CallbackShortcuts(
          bindings: {
            if (canHideList && _nav != null)
              MKeys.primary(LogicalKeyboardKey.backslash, platform: platform):
                  _nav!.toggleList,
            if (multi) ...{
              MKeys.primary(LogicalKeyboardKey.keyA, platform: platform):
                  _selectAll,
              const SingleActivator(LogicalKeyboardKey.escape): () {
                if (!busy) _endMulti();
              },
            },
            MKeys.primary(LogicalKeyboardKey.keyG, platform: platform): () =>
                DesktopDiaryHostScope.of(context).showGraph(),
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
              hideList: canHideList && _nav?.listHidden == true,
              minListWidth: minList,
              listWidth: narrow ? 264 : listWidth,
              defaultListWidth: narrow ? 264 : 300,
              maxListWidth: 380,
              onListWidthChanged: narrow ? null : width.set,
              minDetailWidth: minDetail,
              singlePane: !multi && hasSelection ? .detail : .list,
              list: compact && multi
                  ? Column(
                      children: [
                        Expanded(child: _list(canHideList: false)),
                        SizedBox(height: 220, child: _summary()),
                      ],
                    )
                  : _list(canHideList: canHideList),
              detail: multi
                  ? (compact ? const SizedBox.shrink() : _summary())
                  : Column(
                      children: [
                        if (compact && hasSelection)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: MIconButton(
                              icon: const Icon(LucideIcons.arrowLeft),
                              tooltip: context.l10n.diary.showList,
                              onPressed: () => _select(null),
                            ),
                          ),
                        Expanded(
                          child: hasSelection
                              ? widget.detail(selected, (id) {
                                  widget.clearFilter?.call();
                                  _select(id, reveal: true);
                                })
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
          ),
        );
      },
    );
  }
}
