import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import 'controllers/diary_controller.dart';
import 'controllers/diary_filter.dart';
import 'controllers/diary_selection.dart';
import 'map/map_page.dart';
import 'place/place_editor.dart';
import 'place/place_merge_sheet.dart';

part 'category/desktop_category_page.dart';
part 'tag/desktop_tag_page.dart';
part 'place/desktop_place_page.dart';

typedef OrganizerHost = ({
  VoidCallback showDiaries,
  VoidCallback writeDiary,
  Widget Function(DiarySummary diary) diaryRow,
});

abstract class _OrganizerPage extends ConsumerStatefulWidget {
  const _OrganizerPage({super.key, required this.host, this.findRequest = 0});
  final OrganizerHost host;
  final int findRequest;
}

abstract class _OrganizerState<T extends _OrganizerPage>
    extends ConsumerState<T> {
  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.findRequest != widget.findRequest) {
      detail = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && searchFocus.context != null) searchFocus.requestFocus();
      });
    }
  }

  final search = TextEditingController();
  final searchFocus = FocusNode();
  String? selected;
  String? editing;
  bool detail = false;
  bool matches(String name) =>
      name.toLowerCase().contains(search.text.trim().toLowerCase());

  void select(String id, {bool clear = false}) => setState(() {
    if (clear) search.clear();
    selected = id;
    editing = null;
    detail = true;
  });

  bool _counting = false;

  Future<int?> deletionCount(Future<int?> Function() count) async {
    if (_counting) return null;
    _counting = true;
    try {
      if (!await ref.read(openDiaryRegistryProvider).flushPendingEdits()) {
        if (mounted) toast.error(message: l10n.diary.saveFailed);
        return null;
      }
      if (!mounted) return null;
      return await count();
    } catch (e, s) {
      logger.e('Count diaries before deletion failed', error: e, stackTrace: s);
      if (mounted) toast.error(message: l10n.common.loadFailed);
      return null;
    } finally {
      _counting = false;
    }
  }

  void show(DiaryFilter filter, {bool write = false}) {
    ref.read(diarySelectionProvider.notifier).clear();
    ref.read(homeDiaryFilterProvider.notifier).select(filter);
    if (write) {
      widget.host.writeDiary();
    } else {
      widget.host.showDiaries();
    }
  }

  @override
  void dispose() {
    search.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  Widget panes({
    required String title,
    required String hint,
    required int count,
    required Widget list,
    required Widget browser,
    required VoidCallback create,
    Widget? extra,
    Widget? filters,
    Widget? selectionBar,
    VoidCallback? cancel,
  }) {
    final t = context.l10n;
    final type = context.theme.typography;
    return LayoutBuilder(
      builder: (context, box) {
        final compact = !MListDetail.fitsWidth(box.maxWidth);
        final emptyInList = compact && !detail && browser is MEmptyState;
        return CallbackShortcuts(
          bindings: {
            if (selectionBar == null) ...{
              MKeys.primary(
                LogicalKeyboardKey.keyF,
                platform: context.theme.platform,
              ): () {
                setState(() => detail = false);
                searchFocus.requestFocus();
              },
              MKeys.primary(
                LogicalKeyboardKey.keyN,
                shift: true,
                platform: context.theme.platform,
              ): create,
            },
            const SingleActivator(LogicalKeyboardKey.escape):
                cancel ??
                () {
                  if (editing != null) {
                    setState(() => editing = null);
                  } else if (search.text.isNotEmpty) {
                    setState(search.clear);
                  } else if (searchFocus.hasFocus) {
                    searchFocus.unfocus();
                  } else if (compact) {
                    setState(() => detail = false);
                  }
                },
          },
          child: MListDetail(
            defaultListWidth: 300,
            maxListWidth: 380,
            singlePane: detail ? .detail : .list,
            list: Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 10,
                children: [
                  selectionBar ??
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          spacing: 6,
                          children: [
                            Text(
                              title,
                              style: type.titleMedium.emphasized.text,
                            ),
                            Expanded(
                              child: Text(
                                '$count',
                                style: type.bodySmall.textMuted.tabular,
                              ),
                            ),
                            ?extra,
                            MButton(
                              label: t.desktop.newItem,
                              variant: .tonal,
                              icon: const Icon(LucideIcons.plus),
                              onPressed: create,
                            ),
                          ],
                        ),
                      ),
                  if (selectionBar == null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: MField(
                        controller: search,
                        focusNode: searchFocus,
                        hintText: hint,
                        leading: const Icon(LucideIcons.search, size: 16),
                        onChanged: (_) => setState(() => editing = null),
                      ),
                    ),
                    ?filters,
                  ],
                  Expanded(child: emptyInList ? browser : list),
                ],
              ),
            ),
            detail: compact
                ? Column(
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: MButton(
                          label: title,
                          icon: const Icon(LucideIcons.chevronLeft),
                          variant: .plain,
                          onPressed: () => setState(() => detail = false),
                        ),
                      ),
                      if (!emptyInList) Expanded(child: browser),
                    ],
                  )
                : browser,
          ),
        );
      },
    );
  }

  Widget indexList({
    required List<String> ids,
    String? empty,
    required Widget Function(int, int?) row,
    void Function(List<String>)? persist,
    ScrollController? controller,
    double? itemExtent,
  }) {
    if (ids.isEmpty) {
      if (empty == null) return const SizedBox.shrink();
      return Center(
        child: Text(
          empty,
          style: context.theme.typography.bodyMedium.textMuted,
        ),
      );
    }
    if (persist == null || search.text.trim().isNotEmpty) {
      return ListView.builder(
        controller: controller,
        itemExtent: itemExtent,
        itemCount: ids.length,
        itemBuilder: (_, i) =>
            KeyedSubtree(key: ValueKey(ids[i]), child: row(i, null)),
      );
    }
    return MReorderableList(
      itemIds: ids,
      padding: EdgeInsets.zero,
      longPressToDrag: false,
      onReorderItem: (from, to) {
        if (editing != null || from == to) return;
        final ordered = ids.toList();
        ordered.insert(to, ordered.removeAt(from));
        selected ??= ids.first;
        persist(ordered);
      },
      itemBuilder: (_, i) => row(i, editing == null ? i : null),
    );
  }

  Widget inline(
    String name,
    Future<void> Function(String) save, {
    bool Function(String)? merging,
  }) => _RenameField(
    key: ValueKey(name),
    name: name,
    merging: merging,
    onCancel: () => setState(() => editing = null),
    onSave: save,
  );

  Widget item({
    required String name,
    required Widget icon,
    required int count,
    required bool current,
    required VoidCallback choose,
    String? date,
    String? subtitle,
    String? hoverSubtitle,
    int? drag,
    DiaryFilter? filter,
    VoidCallback? rename,
    VoidCallback? edit,
    VoidCallback? remove,
    String? deleteLabel,
    MMenuEntry<void>? merge,
    bool multi = false,
  }) {
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final type = theme.typography;
    final menu = <MMenuEntry<void>>[
      if (filter != null)
        MMenuEntry(
          value: null,
          label: t.desktop.showInDiaries,
          icon: LucideIcons.bookOpen,
          onSelected: () => show(filter),
        ),
      if (rename != null)
        MMenuEntry(
          value: null,
          label: t.diary.rename,
          icon: LucideIcons.squarePen,
          shortcut: const SingleActivator(LogicalKeyboardKey.f2),
          onSelected: rename,
        ),
      if (edit != null)
        MMenuEntry(
          value: null,
          label: rename == null ? t.desktop.editPlace : t.desktop.editColor,
          icon: rename == null ? LucideIcons.squarePen : LucideIcons.palette,
          onSelected: edit,
        ),
      ?merge,
      if (deleteLabel != null) ...[
        const MMenuDivider(),
        MMenuEntry(
          value: null,
          label: deleteLabel,
          isDestructive: true,
          icon: LucideIcons.trash2,
          enabled: remove != null,
          shortcut: const SingleActivator(LogicalKeyboardKey.backspace),
          onSelected: remove,
        ),
      ],
    ];
    return _IndexInteraction(
      onTap: choose,
      onDoubleTap: rename ?? edit,
      builder: (context, hover, activate) {
        final actions = hover && !multi && menu.isNotEmpty;
        final sub = hover && hoverSubtitle != null ? hoverSubtitle : subtitle;
        final focus = rename ?? edit;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.f2): ?focus,
            if (remove != null) ...{
              const SingleActivator(LogicalKeyboardKey.delete): remove,
              const SingleActivator(LogicalKeyboardKey.backspace): remove,
            },
            if (menu.isNotEmpty)
              const SingleActivator(LogicalKeyboardKey.f10, shift: true): () =>
                  MMenu.show(context, entries: menu),
          },
          child: Semantics(
            selected: current,
            child: MInkWell(
              onTap: activate,
              onSecondaryTapAt: menu.isEmpty
                  ? null
                  : (pos) => MMenu.showAt(context, pos, entries: menu),
              focusIndicator: .inset,
              borderRadius: BorderRadius.circular(MuiRadius.forHeight(36)),
              backgroundColor: current
                  ? (multi ? colors.fillHover : colors.selected)
                  : MColors.transparent,
              hoverColor: current ? colors.fillHover : colors.fill,
              pressedColor: colors.fillHover,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(
                  height: sub == null ? 38 : 52,
                  child: Row(
                    spacing: 8,
                    children: [
                      if (multi) MSelectMark(selected: current),
                      icon,
                      Expanded(
                        child: Column(
                          mainAxisAlignment: .center,
                          crossAxisAlignment: .start,
                          children: [
                            Text(
                              name,
                              style: current
                                  ? type.bodyMedium.emphasized.text
                                  : type.bodyMedium.text,
                              maxLines: 1,
                              overflow: .ellipsis,
                            ),
                            if (sub != null)
                              Text(
                                sub,
                                style: type.bodySmall.textMuted,
                                maxLines: 1,
                                overflow: .ellipsis,
                              ),
                          ],
                        ),
                      ),
                      if (actions) ...[
                        if (date != null && rename != null)
                          MIconButton(
                            diameter: 24,
                            tooltip: t.diary.rename,
                            icon: const Icon(LucideIcons.squarePen, size: 15),
                            onPressed: rename,
                          ),
                        Builder(
                          builder: (anchor) => MIconButton(
                            diameter: 24,
                            tooltip: t.common.more,
                            icon: const Icon(LucideIcons.ellipsis, size: 16),
                            onPressed: () => MMenu.show(anchor, entries: menu),
                          ),
                        ),
                        if (drag != null)
                          MReorderHandle(
                            index: drag,
                            child: Icon(
                              LucideIcons.gripVertical,
                              size: 18,
                              color: colors.textMuted,
                            ),
                          ),
                      ] else if (!multi) ...[
                        if (date != null)
                          Text(date, style: type.bodySmall.textMuted.tabular),
                        SizedBox(
                          width: 32,
                          child: Text(
                            '$count',
                            textAlign: .end,
                            style: type.bodySmall.textMuted.tabular,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget diaries({
    required DiaryFilter filter,
    required Widget icon,
    required String title,
    required int count,
    String? subtitle,
    required List<Widget> actions,
  }) => _Browser(
    host: widget.host,
    filter: filter,
    icon: icon,
    title: title,
    count: count,
    subtitle: subtitle,
    actions: actions,
    view: () => show(filter),
    write: () => show(filter, write: true),
  );
}

class _IndexInteraction extends StatefulWidget {
  const _IndexInteraction({
    required this.onTap,
    required this.onDoubleTap,
    required this.builder,
  });
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;
  final Widget Function(BuildContext, bool, VoidCallback) builder;

  @override
  State<_IndexInteraction> createState() => _IndexInteractionState();
}

class _IndexInteractionState extends State<_IndexInteraction> {
  bool hovered = false;
  final sinceTap = Stopwatch();

  void _tap() {
    final doubleTap = widget.onDoubleTap;
    if (hovered &&
        doubleTap != null &&
        sinceTap.isRunning &&
        sinceTap.elapsed < kDoubleTapTimeout) {
      sinceTap.stop();
      doubleTap();
      return;
    }
    sinceTap
      ..reset()
      ..start();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => hovered = true),
    onExit: (_) => setState(() => hovered = false),
    child: widget.builder(context, hovered, _tap),
  );
}

class _RenameField extends StatefulWidget {
  const _RenameField({
    super.key,
    required this.name,
    required this.onCancel,
    required this.onSave,
    this.merging,
  });
  final String name;
  final VoidCallback onCancel;
  final Future<void> Function(String) onSave;
  final bool Function(String)? merging;
  @override
  State<_RenameField> createState() => _RenameFieldState();
}

class _RenameFieldState extends State<_RenameField> {
  late final controller = TextEditingController(
    text: widget.name,
  )..selection = TextSelection(baseOffset: 0, extentOffset: widget.name.length);
  bool busy = false;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy ||
        controller.value.composing.isValid &&
            !controller.value.composing.isCollapsed) {
      return;
    }
    busy = true;
    final value = widget.merging == null
        ? controller.text.trim()
        : Tag.normalize(controller.text);
    if (value == null || value.isEmpty || value == widget.name) {
      widget.onCancel();
      return;
    }
    await widget.onSave(value);
    if (mounted) widget.onCancel();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onFocusChange: (focused) {
      if (!focused && mounted) submit();
    },
    child: MField(
      autofocus: true,
      controller: controller,
      showClear: false,
      leading: widget.merging == null
          ? null
          : const Icon(LucideIcons.hash, size: 16),
      suffixText: widget.merging?.call(controller.text) == true
          ? '↵ ${context.l10n.diary.placeMerge}'
          : null,
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => submit(),
    ),
  );
}

class _Browser extends ConsumerStatefulWidget {
  const _Browser({
    required this.host,
    required this.filter,
    required this.icon,
    required this.title,
    required this.count,
    required this.subtitle,
    required this.actions,
    required this.view,
    required this.write,
  });
  final OrganizerHost host;
  final DiaryFilter filter;
  final Widget icon;
  final String title;
  final int count;
  final String? subtitle;
  final List<Widget> actions;
  final VoidCallback view, write;
  @override
  ConsumerState<_Browser> createState() => _BrowserState();
}

class _BrowserState extends ConsumerState<_Browser> {
  DiarySort sort = .timeDesc;
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final type = context.theme.typography;
    final f = widget.filter;
    final provider = diaryControllerProvider(
      categoryId: f.categoryId,
      uncategorized: f.uncategorized,
      tagName: f.tagName,
      placeId: f.placeId,
      sortOverride: sort,
    );
    final page = ref.watch(provider);
    final write = MButton(
      label: t.desktop.writeDiary,
      variant: .tonal,
      icon: const Icon(LucideIcons.plus),
      onPressed: widget.write,
    );
    final title = Row(
      spacing: 10,
      children: [
        widget.icon,
        Expanded(
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Text(
                widget.title,
                style: type.titleMedium.emphasized.text,
                maxLines: 1,
                overflow: .ellipsis,
              ),
              Text(
                [
                  widget.count == 0
                      ? t.diary.categoryNoDiary
                      : t.diary.categoryDiaryCount(count: widget.count),
                  ?widget.subtitle,
                ].join(' · '),
                style: type.bodySmall.textMuted,
                maxLines: 1,
                overflow: .ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
    final controls = Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: .center,
      children: [
        if (widget.count > 0 && f.placeId == null)
          MSelect<DiarySort>.inline(
            value: sort,
            semanticLabel: t.diary.sortTitle,
            options: [
              MSelectOption(value: .timeDesc, label: t.diary.sortNewestFirst),
              MSelectOption(value: .timeAsc, label: t.diary.sortOldestFirst),
              MSelectOption(
                value: .lastModifiedDesc,
                label: t.diary.sortModifiedFirst,
              ),
            ],
            onChanged: (value) => setState(() => sort = value),
          ),
        ...widget.actions,
        if (f.placeId == null && widget.count > 0) ...[
          MButton(
            label: t.desktop.showInDiaries,
            variant: .tonal,
            onPressed: widget.view,
          ),
          write,
        ],
      ],
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 10),
          child: LayoutBuilder(
            builder: (_, box) =>
                box.maxWidth <
                    (f.placeId != null
                        ? 610
                        : Localizations.localeOf(context).languageCode == 'zh'
                        ? 700
                        : 790)
                ? Column(
                    crossAxisAlignment: .start,
                    spacing: 8,
                    children: [title, controls],
                  )
                : Row(
                    children: [
                      Expanded(child: title),
                      controls,
                    ],
                  ),
          ),
        ),
        Expanded(
          child: page.buildLoading(
            data: (state) {
              if (state.items.isEmpty && !state.hasMore) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 32),
                  child: MEmptyState(
                    icon: f.placeId == null
                        ? LucideIcons.bookOpen
                        : LucideIcons.mapPin,
                    title: f.placeId == null
                        ? t.desktop.emptyGroup(name: widget.title)
                        : t.desktop.emptyPlace,
                    description: f.placeId != null
                        ? t.desktop.emptyPlaceHint(
                            distance: formatDistance(
                              context,
                              Place.matchRadius.toDouble(),
                            ),
                          )
                        : f.categoryId != null
                        ? t.desktop.emptyCategoryHint
                        : null,
                    action: f.placeId == null ? write : null,
                  ),
                );
              }
              final groups = <String, int>{};
              String month(DiarySummary d) => TimeFormat.monthTitle(d.time);
              final grouped = f.placeId == null && sort != .lastModifiedDesc;
              if (grouped) {
                for (final d in state.items) {
                  groups.update(month(d), (n) => n + 1, ifAbsent: () => 1);
                }
              }
              void more() => ref.read(provider.notifier).loadMore();
              return ListView.builder(
                key: ValueKey((f, sort)),
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                itemCount: state.items.length + (state.hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == state.items.length) {
                    if (state.loadMoreError != null) {
                      return Center(
                        child: MButton(label: t.common.retry, onPressed: more),
                      );
                    }
                    if (!state.isLoadingMore) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (context.mounted) more();
                      });
                    }
                    return const Center(child: MSpinner());
                  }
                  final d = state.items[i];
                  final row = widget.host.diaryRow(d);
                  if (!grouped ||
                      i > 0 && month(state.items[i - 1]) == month(d)) {
                    return row;
                  }
                  final key = month(d);
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
                        child: Row(
                          spacing: 8,
                          children: [
                            Text(key, style: type.bodyMedium.emphasized.text),
                            if (!state.hasMore ||
                                key != month(state.items.last))
                              Text(
                                t.diary.categoryDiaryCount(count: groups[key]!),
                                style: type.bodySmall.textMuted,
                              ),
                          ],
                        ),
                      ),
                      row,
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
