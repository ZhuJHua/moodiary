import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../widget/diary_match_text.dart';

String _range(BuildContext context, DateRangePreset preset) => switch (preset) {
  .all => context.l10n.diary.rangeAll,
  .last7Days => context.l10n.diary.rangeLast7,
  .last30Days => context.l10n.diary.rangeLast30,
  .thisYear => context.l10n.diary.rangeThisYear,
  .custom => context.l10n.common.custom,
};

class DesktopSearchField extends ConsumerStatefulWidget {
  const DesktopSearchField({
    super.key,
    required this.controller,
    required this.focus,
    required this.shortcut,
    required this.onOpen,
  });
  final TextEditingController controller;
  final FocusNode focus;
  final String shortcut;
  final VoidCallback onOpen;
  @override
  ConsumerState<DesktopSearchField> createState() => _FieldState();
}

class _FieldState extends ConsumerState<DesktopSearchField> {
  final portal = OverlayPortalController();
  Timer? debounce;
  String? selected;
  String get query => widget.controller.text.trim();
  bool get composing =>
      widget.controller.value.isComposingRangeValid &&
      !widget.controller.value.composing.isCollapsed;
  DiarySearchController get controller =>
      ref.read(diarySearchControllerProvider.notifier);
  @override
  void initState() {
    super.initState();
    widget.focus.addListener(_focus);
    widget.controller.addListener(_compositionChanged);
  }

  @override
  void dispose() {
    debounce?.cancel();
    widget.focus.removeListener(_focus);
    widget.controller.removeListener(_compositionChanged);
    super.dispose();
  }

  void _focus() {
    if (widget.focus.hasFocus) {
      selected = null;
      portal.show();
      if (!DesktopDiaryHostScope.of(context).results) {
        controller.clear();
        if (query.isNotEmpty && !composing) unawaited(controller.search(query));
      }
    } else {
      debounce?.cancel();
      portal.hide();
    }
    setState(() {});
  }

  // An IME can commit the same text by changing only the composing range.
  bool wasComposing = false;
  void _compositionChanged() {
    final committed = wasComposing && !composing;
    wasComposing = composing;
    if (committed && widget.focus.hasFocus && query.isNotEmpty) _changed(query);
  }

  void _changed(String value) {
    debounce?.cancel();
    setState(() => selected = null);
    if (composing) return;
    if (query.isEmpty) {
      controller.clear();
      if (DesktopDiaryHostScope.of(context).results) {
        DesktopDiaryHostScope.of(context).closeResults();
      }
      return;
    }
    debounce = Timer(const Duration(milliseconds: 200), () {
      if (!composing) unawaited(controller.search(query));
    });
  }

  void _show() {
    debounce?.cancel();
    widget.focus.unfocus();
    widget.onOpen();
    DesktopDiaryHostScope.of(context).showResults();
  }

  static const _previewed = 3;
  List<DiarySearchHit> _words(DiarySearchState state) =>
      state.results.take(_previewed).toList();
  List<DiarySearchHit> _related(DiarySearchState state) =>
      state.relatedHits.take(_previewed).toList();

  void _submit({bool all = false}) {
    if (composing || query.isEmpty) return;
    final state = ref.read(diarySearchControllerProvider);
    if (state.query != query) {
      unawaited(controller.search(query));
    } else if (!all && !state.isSearching) {
      final hits = [..._words(state), ..._related(state)];
      if (_activeOf(hits, selected) case final hit?) {
        _open(hit);
        return;
      }
    }
    controller.recordHistory();
    _show();
  }

  void _open(DiarySearchHit hit) {
    controller.recordHistory();
    widget.focus.unfocus();
    widget.onOpen();
    ref.read(homeDiaryFilterProvider.notifier).reset();
    DesktopDiaryHostScope.of(context).open(hit.diary.id);
  }

  void _browse({String? place, String? tag, DateRangePreset range = .all}) {
    widget.controller.clear();
    unawaited(
      controller.browse(tagName: tag, placeId: place, datePreset: range),
    );
    _show();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (composing || event is KeyUpEvent) return .ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        widget.focus.unfocus();
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        _submit(all: HardwareKeyboard.instance.isShiftPressed);
      case LogicalKeyboardKey.arrowDown:
      case LogicalKeyboardKey.arrowUp:
        final state = ref.read(diarySearchControllerProvider);
        final hits = [..._words(state), ..._related(state)];
        if (_activeOf(hits, selected) case final hit?) {
          final step = event.logicalKey == LogicalKeyboardKey.arrowUp ? -1 : 1;
          final next = hits[(hits.indexOf(hit) + step) % hits.length];
          setState(() => selected = next.diary.id);
        }
      default:
        return .ignored;
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.focus.hasFocus;
    final state = focused ? ref.watch(diarySearchControllerProvider) : null;
    final history = focused
        ? ref.watch(
            kvValueOrProvider(MoodiaryKVs.searchHistory, const <String>[]),
          )
        : const <String>[];
    return Semantics(
      container: true,
      child: OverlayPortal.overlayChildLayoutBuilder(
        controller: portal,
        overlayChildBuilder: (context, layout) {
          if (state == null) return const SizedBox.shrink();
          final origin = layout.childPaintTransform.getTranslation();
          final width = (layout.overlaySize.width - 24).clamp(0.0, 560.0);
          final center = origin.x + layout.childSize.width / 2;
          return Positioned(
            top: origin.y + layout.childSize.height + 10,
            left: (center - width / 2).clamp(
              12.0,
              layout.overlaySize.width - width - 12,
            ),
            width: width,
            bottom: 12,
            child: Align(
              alignment: .topCenter,
              child: TextFieldTapRegion(
                groupId: portal,
                child: MPopover(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      child: MListGroup(
                        children: [_panel(context, state, history)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        child: Focus(
          canRequestFocus: false,
          onKeyEvent: _key,
          child: ValueListenableBuilder(
            valueListenable: widget.controller,
            builder: (context, value, _) => MField(
              groupId: portal,
              minHeight: 28,
              hintText: context.l10n.diary.searchPlaceholder,
              focusNode: widget.focus,
              controller: widget.controller,
              leading: const Icon(LucideIcons.search, size: 16),
              trailing: value.text.isEmpty
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(end: 10),
                      child: Text(
                        focused ? 'Esc' : widget.shortcut,
                        style: context.theme.typography.bodySmall.textMuted,
                      ),
                    )
                  : null,
              textInputAction: .search,
              onChanged: _changed,
              onSubmitted: (_) => _submit(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(
    BuildContext context,
    DiarySearchState state,
    List<String> history,
  ) {
    final pending = composing || state.isSearching || state.query != query;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (query.isEmpty) ...[
          if (history.isNotEmpty) ...[
            MListHeader(
              first: true,
              title: context.l10n.diary.recentSearches,
              trailing: MButton(
                label: context.l10n.diary.searchHistoryClear,
                variant: .link,
                size: .sm,
                onPressed: controller.clearHistory,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final q in history)
                    MChip(
                      label: q,
                      onTap: () {
                        widget.controller.text = q;
                        widget.focus.requestFocus();
                        _changed(q);
                      },
                      onRemove: () => controller.removeHistory(q),
                      removeTooltip: context.l10n.common.clear,
                    ),
                ],
              ),
            ),
          ],
          MListHeader(
            first: history.isEmpty,
            title: context.l10n.diary.browseByDate,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in [
                  DateRangePreset.last7Days,
                  DateRangePreset.last30Days,
                  DateRangePreset.thisYear,
                ])
                  MChip(
                    label: _range(context, p),
                    onTap: () => _browse(range: p),
                  ),
              ],
            ),
          ),
          _Related(
            query: '',
            onTag: (tag) => _browse(tag: tag),
            onPlace: (id) => _browse(place: id),
          ),
        ] else if (pending)
          MListHeader(
            first: true,
            title: context.l10n.diary.keywordMatches,
            trailing: const MSpinner(size: MSpinner.xs),
          )
        else
          ..._preview(context, state),
      ],
    );
  }

  List<Widget> _preview(BuildContext context, DiarySearchState state) {
    final words = _words(state);
    final related = _related(state);
    final active = _activeOf([...words, ...related], selected);
    final finding = state.findingRelated;
    final viewAllShortcut = MKeys.label(
      const SingleActivator(LogicalKeyboardKey.enter, shift: true),
      platform: context.theme.platform,
    );
    final viewAll = MButton(
      label: '${context.l10n.diary.viewAllResults}  $viewAllShortcut',
      variant: .link,
      size: .sm,
      onPressed: () => _submit(all: true),
    );
    Widget tile(DiarySearchHit hit) => _HitTile(
      hit: hit,
      query: query,
      active: hit == active,
      onTap: () => _open(hit),
      compact: true,
    );
    return [
      if (words.isNotEmpty) ...[
        MListHeader(
          first: true,
          title: context.l10n.diary.keywordMatches,
          trailing: Row(
            mainAxisSize: .min,
            spacing: 12,
            children: [
              Text(
                context.l10n.diary.timelineMonthCount(count: state.totalCount),
                style: context.theme.typography.bodySmall.textMuted,
              ),
              viewAll,
            ],
          ),
        ),
        for (final hit in words) tile(hit),
      ] else if (related.isEmpty && !finding)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Text(
            context.l10n.diary.searchNoResult,
            style: context.theme.typography.bodyMedium.textMuted,
          ),
        ),
      _Related(
        query: query,
        onTag: (tag) => _browse(tag: tag),
        onPlace: (id) => _browse(place: id),
      ),
      if (finding || related.isNotEmpty) ...[
        if (words.isNotEmpty) const SizedBox(height: 12),
        MListHeader(
          first: true,
          title: context.l10n.diary.semanticMatches,
          trailing: finding
              ? const MSpinner(size: MSpinner.xs)
              : words.isEmpty
              ? viewAll
              : null,
        ),
        for (final hit in related) tile(hit),
      ],
    ];
  }
}

DiarySearchHit? _activeOf(List<DiarySearchHit> hits, String? selected) =>
    hits.where((hit) => hit.diary.id == selected).firstOrNull ??
    hits.firstOrNull;

class _Related extends ConsumerWidget {
  const _Related({
    required this.query,
    required this.onTag,
    required this.onPlace,
  });
  final String query;
  final ValueChanged<String> onTag, onPlace;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typo = context.theme.typography;
    final places = ref.watch(placeMapProvider);
    final footprints = ref.watch(placeFootprintsProvider).value;
    final tags = ref.watch(tagCatalogProvider).value?.usage;
    bool matches(String name) =>
        name.toLowerCase().contains(query.toLowerCase());
    final popular = [...?footprints?.entries]
      ..sort((a, b) => b.value.count.compareTo(a.value.count));
    final usage = [...?tags]..sort((a, b) => b.count.compareTo(a.count));
    Widget chip(
      String label,
      int count,
      VoidCallback tap, {
      bool place = false,
    }) {
      if (query.isEmpty) {
        return MChip(
          label: label,
          leading: place ? const Icon(LucideIcons.mapPin, size: 14) : null,
          trailing: Text('$count', style: typo.bodySmall.textMuted),
          onTap: tap,
        );
      }
      final colors = context.theme.colors;
      return MInkWell(
        shape: const StadiumBorder(),
        backgroundColor: colors.fill,
        hoverColor: colors.fillHover,
        pressedColor: colors.fillPressed,
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: .min,
            spacing: 5,
            children: [
              if (place)
                Icon(LucideIcons.mapPin, size: 14, color: colors.textMuted),
              Flexible(
                child: DiaryMatchText(
                  label,
                  query: query,
                  style: typo.bodySmall.text,
                ),
              ),
              Text(
                context.l10n.diary.timelineMonthCount(count: count),
                style: typo.bodySmall.textMuted,
              ),
            ],
          ),
        ),
      );
    }

    final chips = [
      for (final tag
          in usage.where((tag) => tag.count > 0 && matches(tag.name)).take(4))
        chip('#${tag.name}', tag.count, () => onTag(tag.name)),
      for (final entry
          in popular
              .where(
                (e) =>
                    places.containsKey(e.key) && matches(places[e.key]!.name),
              )
              .take(2))
        chip(
          places[entry.key]!.name,
          entry.value.count,
          () => onPlace(entry.key),
          place: true,
        ),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        if (query.isNotEmpty) const SizedBox(height: 12),
        MListHeader(
          first: query.isNotEmpty,
          title: query.isEmpty
              ? context.l10n.diary.frequentTagsPlaces
              : context.l10n.diary.tagsAndPlaces,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Wrap(spacing: 6, runSpacing: 6, children: chips),
        ),
      ],
    );
  }
}

class _HitTile extends ConsumerWidget {
  const _HitTile({
    required this.hit,
    required this.query,
    required this.active,
    required this.onTap,
    this.compact = false,
  });
  final DiarySearchHit hit;
  final String query;
  final bool active, compact;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = hit.diary;
    final tags = resolveTagNames(
      d.tagIds,
      ref.watch(tagsByIdProvider).value ?? const {},
    );
    final row = DiaryListRow.fromDiary(
      d,
      ref.watch(placeByIdProvider(d.placeId))?.name,
      markedExcerpt: hit.excerpt,
    );
    return DesktopDiaryTile(
      row: row,
      thumbnail: compact ? 42 : 52,
      spacing: 4,
      query: hit.keyword ? query : '',
      selected: active,
      onTap: onTap,
      lines: compact ? 1 : 2,
      date: formatDesktopEntryTime(context, d.time),
      metadata: [
        if (row.placeName != null) row.placeName!,
        if (row.imageCount > 0)
          context.l10n.media.imageCount(count: row.imageCount),
        if (tags.isNotEmpty) tags.map((tag) => '#${tag.name}').join('  '),
      ].join(' · '),
    );
  }
}

class DesktopSearchPage extends ConsumerStatefulWidget {
  const DesktopSearchPage({super.key});

  @override
  ConsumerState<DesktopSearchPage> createState() => _SearchState();
}

class _SearchState extends ConsumerState<DesktopSearchPage> {
  String? selected;
  final _scroll = ScrollController(keepScrollOffset: false);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  DiarySearchController get controller =>
      ref.read(diarySearchControllerProvider.notifier);
  void _back() {
    final nav = DesktopDiaryHostScope.of(context);
    nav.closeResults();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(diarySearchControllerProvider);
    ref.listen(
      diarySearchControllerProvider.select((state) => state.query),
      (_, _) => setState(() => selected = null),
    );
    final typo = context.theme.typography;
    // Rows never shift: related diaries follow the last keyword page.
    final showRelated =
        !s.hasMore && (s.findingRelated || s.related.isNotEmpty);
    final related = showRelated ? s.relatedHits : const <DiarySearchHit>[];
    final active = _activeOf([...s.results, ...related], selected);
    final filtered =
        s.categoryId != null ||
        s.placeId != null ||
        s.tagName != null ||
        s.datePreset != .all;
    final places = ref.watch(placeMapProvider);
    final categories = ref.watch(orderedCategoriesProvider).value;
    final tags = ref.watch(tagCatalogProvider).value?.usage;
    Widget filter(
      String all,
      String? value,
      Map<String, String> choices,
      ValueChanged<String?> change,
    ) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 180),
      child: MSelect<String>(
        value: value ?? '',
        options: [
          MSelectOption(value: '', label: all),
          for (final e in choices.entries)
            MSelectOption(value: e.key, label: e.value),
        ],
        onChanged: (v) => change(v.isEmpty ? null : v),
      ),
    );
    void reset() {
      if (s.query.isEmpty) {
        _back();
        return;
      }
      unawaited(controller.resetFilters());
    }

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: .center,
            children: [
              MButton(
                label: context.muiL10n.back,
                icon: const Icon(LucideIcons.arrowLeft),
                variant: .neutral,
                onPressed: _back,
              ),
              if (!s.isSearching)
                Visibility(
                  visible: !s.findingRelated,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: Text(
                    context.l10n.diary.resultCount(
                      count: s.totalCount + s.related.length,
                    ),
                    style: typo.bodySmall.textMuted.tabular,
                  ),
                ),
              Builder(
                builder: (anchor) => MSelect<DateRangePreset>(
                  value: s.datePreset,
                  options: [
                    for (final p in DateRangePreset.values)
                      MSelectOption(
                        value: p,
                        label:
                            p == .custom &&
                                s.customStart != null &&
                                s.customEnd != null
                            ? '${formatDesktopMonthDay(context, s.customStart!)} – ${formatDesktopMonthDay(context, s.customEnd!)}'
                            : _range(context, p),
                      ),
                  ],
                  onChanged: (preset) async {
                    if (preset != .custom) {
                      await controller.setDatePreset(preset);
                      return;
                    }
                    final picked = await MDateRangePicker.show(
                      anchor,
                      anchor: .widget(anchor),
                      first: DateTime(1949, 10),
                      last: DateTime.now(),
                      initial: s.customStart == null
                          ? null
                          : (start: s.customStart!, end: s.customEnd!),
                    );
                    if (!mounted || picked == null) return;
                    final range = picked.range;
                    if (range == null) {
                      await controller.setDatePreset(.all);
                    } else {
                      await controller.setCustomRange(range.start, range.end);
                    }
                  },
                ),
              ),
              filter(context.l10n.diary.allCategories, s.categoryId, {
                for (final c in categories ?? const <Category>[])
                  c.id: c.categoryName,
              }, controller.setCategory),
              filter(context.l10n.diary.allTags, s.tagName, {
                if (tags != null)
                  for (final tag in tags) tag.name: tag.name,
              }, controller.setTag),
              filter(context.l10n.diary.allPlaces, s.placeId, {
                for (final p in places.values) p.id: p.name,
              }, controller.setPlace),
              if (filtered)
                MButton(
                  label: context.l10n.common.reset,
                  variant: .plain,
                  onPressed: reset,
                ),
              MSelect<SearchSort>(
                value: s.sort,
                options: [
                  MSelectOption(
                    value: .relevance,
                    label: context.l10n.diary.searchSortRelevance,
                  ),
                  MSelectOption(
                    value: .timeDesc,
                    label: context.l10n.diary.searchSortNewest,
                  ),
                  MSelectOption(
                    value: .timeAsc,
                    label: context.l10n.diary.searchSortOldest,
                  ),
                ],
                onChanged: controller.setSort,
              ),
            ],
          ),
        ),
        if (s.isSearching)
          const Expanded(child: Center(child: MSpinner()))
        else if (active == null && !showRelated)
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: MEmptyState(
                  icon: LucideIcons.search,
                  title: context.l10n.diary.searchNoResult,
                  action: !filtered
                      ? null
                      : s.datePreset != .all && s.query.isNotEmpty
                      ? MButton(
                          label: context.l10n.diary.searchAllTime,
                          variant: .tonal,
                          onPressed: () => controller.setDatePreset(.all),
                        )
                      : MButton(
                          label: context.l10n.common.reset,
                          variant: .tonal,
                          onPressed: reset,
                        ),
                ),
              ),
            ),
          )
        else
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  SizedBox(
                    width: (box.maxWidth * 0.44).clamp(280, 420),
                    child: CustomScrollView(
                      controller: _scroll,
                      slivers: [
                        const SliverPadding(padding: EdgeInsets.only(top: 8)),
                        _hits(
                          s.results,
                          query: s.query,
                          active: active,
                          more: s.hasMore,
                        ),
                        if (showRelated)
                          SliverMainAxisGroup(
                            slivers: [
                              PinnedHeaderSliver(
                                child: ColoredBox(
                                  color: context.theme.colors.background,
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      8,
                                      s.results.isEmpty ? 0 : 16,
                                      8,
                                      0,
                                    ),
                                    child: MListGroup(
                                      children: [
                                        MListHeader(
                                          first: true,
                                          title: context
                                              .l10n
                                              .diary
                                              .semanticMatches,
                                          trailing: s.findingRelated
                                              ? const MSpinner(
                                                  size: MSpinner.xs,
                                                )
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              _hits(related, query: s.query, active: active),
                            ],
                          ),
                        const SliverPadding(
                          padding: EdgeInsets.only(bottom: 8),
                        ),
                      ],
                    ),
                  ),
                  const MDivider.vertical(),
                  Expanded(
                    child: active == null
                        ? const SizedBox.shrink()
                        : DesktopDiaryPreview(
                            onOpenDiary: (id) =>
                                DesktopDiaryHostScope.of(context).open(id),
                            key: ValueKey((
                              active.diary.id,
                              s.query,
                              active.keyword,
                            )),
                            diary: active.diary,
                            query: active.keyword ? s.query : '',
                          ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _hits(
    List<DiarySearchHit> hits, {
    required String query,
    required DiarySearchHit? active,
    bool more = false,
  }) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    sliver: SliverList.builder(
      itemCount: hits.length + (more ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == hits.length) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(controller.loadMore());
          });
          return const Center(child: MSpinner());
        }
        final hit = hits[i];
        return _HitTile(
          hit: hit,
          query: query,
          active: hit == active,
          onTap: () => setState(() => selected = hit.diary.id),
        );
      },
    ),
  );
}
