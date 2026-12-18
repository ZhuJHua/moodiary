part of '../desktop_organizer.dart';

/// Only unsaved drafts need a setter. Persisted entries follow repository events.
typedef PlaceDraft = ({
  String id,
  String? placeId,
  ValueChanged<String?>? changePlace,
});

typedef PlaceChangeGuard = Future<void> Function(
  List<String> removed,
  Future<void> Function(PlaceDraft? draft) commit,
);

class DesktopPlacePage extends _OrganizerPage {
  const DesktopPlacePage({
    super.key,
    required super.host,
    super.findRequest,
    this.guardChange,
  });
  final PlaceChangeGuard? guardChange;
  @override
  ConsumerState<DesktopPlacePage> createState() => _DesktopPlaceState();
}

class _DesktopPlaceState extends _OrganizerState<DesktopPlacePage> {
  Set<String>? merging;
  bool expanded = false;

  void begin(Place place) => setState(() {
    search.clear();
    selected = place.id;
    merging = {place.id};
    detail = false;
  });
  void cancel() => setState(() => merging = null);

  Future<void> edit([Place? place]) async {
    final saved = await showPlaceEditor(context, ref, existing: place);
    if (!mounted || saved == null) return;
    select(saved.id, clear: true);
    toast.success(
      message: place == null
          ? l10n.diary.placeCreated(name: saved.name)
          : l10n.diary.placeSaved,
    );
  }

  Future<void> _change(
    List<String> removed,
    Future<void> Function(PlaceDraft? draft) commit,
  ) async {
    if (!mounted) return;
    final guard = widget.guardChange;
    if (guard == null) {
      await commit(null);
    } else {
      await guard(removed, (draft) async {
        if (mounted) await commit(draft);
      });
    }
  }

  Future<void> remove(Place place) async {
    final ok = await MAlert.confirm(
      context,
      title: l10n.diary.placeDeleteTitle(name: place.name),
      message: l10n.diary.placeDeleteMessage(name: place.name),
      confirmLabel: l10n.common.delete,
      isDestructive: true,
    );
    if (!mounted || !ok) return;
    await _change([place.id], (draft) async {
      final deleted = await ref
          .read(placeControllerProvider.notifier)
          .deletePlace(place.id);
      if (!deleted) {
        if (mounted) toast.error(message: l10n.diary.placeDeleteBlocked);
        return;
      }
      if (draft?.placeId == place.id) draft?.changePlace?.call(null);
      if (!mounted) return;
      if (ref.read(homeDiaryFilterProvider).placeId == place.id) {
        ref.read(homeDiaryFilterProvider.notifier).reset();
      }
      toast.success(message: l10n.diary.placeDeleted);
    });
  }

  Future<void> merge(List<Place> candidates) async {
    final choice = await showPlaceMergeSheet(context, candidates: candidates);
    if (!mounted || choice == null) return;
    final controller = ref.read(placeControllerProvider.notifier);
    final removed = [
      for (final p in candidates)
        if (p.id != choice.keptId) p.id,
    ];
    await _change(removed, (draft) async {
      final record = await controller.mergePlaces(
        keptId: choice.keptId,
        finalName: choice.name,
        removedIds: removed,
      );
      if (record == null) {
        if (mounted) toast.error(message: l10n.diary.placeSaveFailed);
        return;
      }
      final original =
          draft != null &&
              draft.changePlace != null &&
              removed.contains(draft.placeId)
          ? (id: draft.id, placeId: draft.placeId!)
          : null;
      if (original != null) draft?.changePlace?.call(choice.keptId);
      if (!mounted) return;
      final filter = ref.read(homeDiaryFilterProvider);
      final redirected = removed.contains(filter.placeId)
          ? DiaryFilter.place(choice.keptId)
          : null;
      if (redirected != null) {
        ref.read(homeDiaryFilterProvider.notifier).select(redirected);
      }
      merging = null;
      select(choice.keptId);
      MSnackbar.show(
        context,
        message: l10n.diary.placeMerged(name: choice.name),
        icon: LucideIcons.mapPinCheck,
        action: MSnackbarAction(
          label: l10n.diary.placeUndo,
          onPressed: () => _undoMerge(record, original, filter, redirected),
        ),
      );
    });
  }

  Future<void> _undoMerge(
    PlaceMergeRecord record,
    ({String id, String placeId})? original,
    DiaryFilter filter,
    DiaryFilter? redirected,
  ) => _change(const [], (draft) async {
    final restore =
        original != null &&
        draft != null &&
        draft.id == original.id &&
        draft.placeId == record.kept.id;
    // The guard may have just saved a draft that did not exist at merge time.
    final undo = restore && draft.changePlace == null
        ? PlaceMergeRecord(
            kept: record.kept,
            removed: record.removed,
            diaryRemap: {...record.diaryRemap, original.id: original.placeId},
          )
        : record;
    if (!await ref.read(placeControllerProvider.notifier).undoMerge(undo)) {
      if (mounted) toast.error(message: l10n.diary.placeUndoFailed);
      return;
    }
    if (restore) draft.changePlace?.call(original.placeId);
    if (!mounted) return;
    // Switching filters would close a new or manually reassigned blank draft.
    final conflictingDraft =
        draft?.changePlace != null &&
        !restore &&
        draft?.placeId != filter.placeId;
    if (!conflictingDraft &&
        redirected != null &&
        identical(ref.read(homeDiaryFilterProvider), redirected)) {
      ref.read(homeDiaryFilterProvider.notifier).select(filter);
    }
    toast.success(message: l10n.diary.placeUndone);
  });

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final footprints = ref.watch(placeFootprintsProvider).value;
    final references = ref.watch(referencedPlaceIdsProvider);
    bool blocked(Place p) => references.value?.contains(p.id) ?? true;
    String range(Place p) {
      final stat = footprints?[p.id];
      if (stat == null) return t.diary.placeNoDiary;
      final first = TimeFormat.yearMonth(stat.first),
          last = TimeFormat.yearMonth(stat.last);
      return first == last ? first : '$first – $last';
    }

    Widget icon(Place p) => Icon(
      placeIconOf(p.icon),
      size: 20,
      color: p.icon == null
          ? context.theme.colors.textMuted
          : placeIconColor(context, p.icon),
    );
    return ref
        .watch(orderedPlacesProvider)
        .buildLoading(
          data: (all) {
            final rows = all.where((p) => matches(p.name)).toList();
            final active =
                rows.where((p) => p.id == selected).firstOrNull ??
                rows.firstOrNull;
            final empty = all.isEmpty
                ? t.diary.placeEmpty
                : t.diary.placeNoMatch;
            final multi = merging != null;
            final candidates = all
                .where((p) => merging?.contains(p.id) ?? false)
                .toList();
            return panes(
              title: t.diary.mapPlaces,
              count: all.length,
              hint: t.diary.placeSearchHint,
              create: edit,
              extra: MButton(
                variant: .plain,
                label: t.diary.placeMerge,
                onPressed: active == null || all.length < 2
                    ? null
                    : () => begin(active),
              ),
              cancel: multi
                  ? cancel
                  : expanded
                  ? () => setState(() => expanded = false)
                  : null,
              selectionBar: !multi
                  ? null
                  : Row(
                      children: [
                        Expanded(
                          child: Text(
                            t.diary.placeSelectedTitle(
                              count: candidates.length,
                            ),
                            style: context
                                .theme
                                .typography
                                .bodyMedium
                                .emphasized
                                .text,
                          ),
                        ),
                        MButton(
                          size: .sm,
                          label: t.common.cancel,
                          variant: .plain,
                          onPressed: cancel,
                        ),
                        MButton(
                          size: .sm,
                          label: t.diary.placeMerge,
                          onPressed: candidates.length < 2
                              ? null
                              : () => merge(candidates),
                        ),
                      ],
                    ),
              list: indexList(
                ids: [for (final p in rows) p.id],
                persist: multi
                    ? null
                    : (ids) {
                        MoodiaryKVs.placeOrder
                            .getNotifierOr(const [])
                            .updateFromStorage(ids);
                        MoodiaryKVs.placeOrder.set(ids);
                      },
                row: (i, drag) {
                  final p = rows[i];
                  final count = footprints?[p.id]?.count ?? 0;
                  final distance = active == null || active == p
                      ? null
                      : distanceMeters(
                          active.latitude,
                          active.longitude,
                          p.latitude,
                          p.longitude,
                        );
                  return item(
                    name: p.name,
                    icon: icon(p),
                    count: count,
                    multi: multi,
                    drag: drag,
                    subtitle: multi
                        ? placeCountLabel(context, count)
                        : range(p),
                    hoverSubtitle: multi || distance == null
                        ? null
                        : t.diary.placeDistanceAway(
                            distance: formatDistance(context, distance),
                          ),
                    current: multi ? merging!.contains(p.id) : p == active,
                    choose: () {
                      if (!multi) {
                        select(p.id);
                        return;
                      }
                      setState(() {
                        if (!merging!.remove(p.id)) merging!.add(p.id);
                      });
                    },
                    filter: multi ? null : DiaryFilter.place(p.id),
                    edit: multi ? null : () => edit(p),
                    remove: multi || blocked(p) ? null : () => remove(p),
                    deleteLabel: multi ? null : t.common.delete,
                    merge: multi
                        ? null
                        : MMenuEntry(
                            value: null,
                            label: t.diary.placeMerge,
                            icon: LucideIcons.merge,
                            enabled: all.length >= 2,
                            onSelected: () => begin(p),
                          ),
                  );
                },
              ),
              browser: active == null
                  ? MEmptyState(
                      icon: LucideIcons.mapPin,
                      title: empty,
                      action: all.isEmpty
                          ? MButton(label: t.diary.placeNew, onPressed: edit)
                          : null,
                    )
                  : LayoutBuilder(
                      builder: (_, box) => Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          Padding(
                            padding: expanded
                                ? EdgeInsets.zero
                                : const EdgeInsets.fromLTRB(24, 16, 24, 0),
                            child: SizedBox(
                              height: expanded
                                  ? box.maxHeight
                                  : (box.maxHeight * .43).clamp(0, 356),
                              child: MClip(
                                borderRadius: expanded
                                    ? BorderRadius.zero
                                    : context.theme.containerBorderRadius(
                                        .group,
                                      ),
                                child: DesktopFootprintMap(
                                  places: all,
                                  active: active,
                                  onSelect: (p) => select(p.id, clear: true),
                                  expanded: expanded,
                                  toggle: () =>
                                      setState(() => expanded = !expanded),
                                ),
                              ),
                            ),
                          ),
                          if (!expanded)
                            Expanded(
                              child: diaries(
                                filter: .place(active.id),
                                icon: icon(active),
                                title: active.name,
                                count: footprints?[active.id]?.count ?? 0,
                                subtitle: [
                                  if (footprints?[active.id] != null)
                                    range(active),
                                  '${active.latitude.toStringAsFixed(4)}, ${active.longitude.toStringAsFixed(4)}',
                                ].join(' · '),
                                actions: multi
                                    ? []
                                    : [
                                        MButton(
                                          label: t.desktop.showInDiaries,
                                          variant: .plain,
                                          onPressed: () =>
                                              show(.place(active.id)),
                                        ),
                                        MButton(
                                          label: t.desktop.editPlace,
                                          variant: .tonal,
                                          onPressed: () => edit(active),
                                        ),
                                        MButton(
                                          label: '${t.diary.placeMerge}…',
                                          variant: .tonal,
                                          onPressed: all.length < 2
                                              ? null
                                              : () => begin(active),
                                        ),
                                        MIconButton(
                                          icon: const Icon(
                                            LucideIcons.trash2,
                                            size: 16,
                                          ),
                                          foregroundColor:
                                              context.theme.colors.danger.text,
                                          tooltip: references.hasError
                                              ? t.common.loadFailed
                                              : blocked(active)
                                              ? t.diary.placeDeleteBlocked
                                              : t.common.delete,
                                          onPressed: blocked(active)
                                              ? null
                                              : () => remove(active),
                                        ),
                                      ],
                              ),
                            ),
                        ],
                      ),
                    ),
            );
          },
        );
  }
}
