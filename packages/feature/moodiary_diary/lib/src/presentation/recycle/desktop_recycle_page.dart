import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

class DesktopRecyclePage extends ConsumerStatefulWidget {
  const DesktopRecyclePage({super.key});
  @override
  ConsumerState<DesktopRecyclePage> createState() => _RecycleState();
}

class _RecycleFailure implements Exception {
  const _RecycleFailure();
}

class _RecycleState extends ConsumerState<DesktopRecyclePage> {
  final focus = FocusNode();
  String? current, anchor;
  bool multi = false, busy = false;
  final checked = <String>{};
  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  void _select(Iterable<Diary> diaries) {
    focus.requestFocus();
    setState(() {
      multi = true;
      checked
        ..clear()
        ..addAll(diaries.map((d) => d.id));
      anchor = checked.firstOrNull;
    });
  }

  void _done() => setState(() {
    multi = false;
    checked.clear();
    anchor = null;
  });

  void _tap(List<Diary> list, int index) {
    focus.requestFocus();
    final id = list[index].id;
    setState(() {
      if (!multi) {
        current = id;
        return;
      }
      final start = list.indexWhere((d) => d.id == anchor);
      if (HardwareKeyboard.instance.isShiftPressed && start >= 0) {
        final (a, b) = start < index ? (start, index) : (index, start);
        checked.addAll(list.getRange(a, b + 1).map((d) => d.id));
      } else {
        if (!checked.remove(id)) checked.add(id);
        anchor = id;
      }
    });
  }

  Future<void> _apply(
    List<Diary> items, {
    bool purge = false,
    bool clear = false,
  }) async {
    if (busy || items.isEmpty) return;
    setState(() => busy = true);
    try {
      if (purge) {
        final single = items.length == 1 && !clear;
        final confirmed = await MAlert.confirm(
          context,
          isDestructive: true,
          title: clear
              ? context.l10n.diary.recycleClearTitle
              : context.l10n.diary.recyclePurgeTitle,
          message: clear
              ? context.l10n.diary.recycleClearMessage(count: items.length)
              : single
              ? context.l10n.diary.recyclePurgeMessage
              : context.l10n.diary.recyclePurgeMany(count: items.length),
          confirmLabel: clear
              ? context.l10n.diary.recycleClearConfirm
              : context.l10n.diary.recyclePurgeConfirm,
          content: single ? _object(items.single) : null,
        );
        if (!mounted || !confirmed) return;
      }
      final bin = ref.read(recycleBinDiariesProvider.notifier);
      var successes = 0;
      try {
        final ran = await WriteScope.run(context, () async {
          for (final item in items) {
            if (purge
                ? await bin.permanentDelete(item.id)
                : await bin.restore(item)) {
              successes++;
            }
          }
          if (successes != items.length) throw const _RecycleFailure();
        });
        if (!mounted || !ran) return;
        toast.success(
          message: clear
              ? context.l10n.diary.recycleCleared(count: successes)
              : purge
              ? context.l10n.diary.recyclePurged
              : context.l10n.diary.recycleRestored,
        );
        _done();
      } on _RecycleFailure {
        if (!mounted) return;
        toast.error(
          message: purge
              ? context.l10n.diary.recyclePurgeFailed
              : successes == 0
              ? context.l10n.diary.recycleRestoreFailed
              : context.l10n.diary.recycleRestorePartial(
                  restored: successes,
                  failed: items.length - successes,
                ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _photos(int n) =>
      n == 0 ? '' : context.l10n.media.imageCount(count: n);
  Widget _object(Diary d) {
    final theme = context.theme;
    final title = DiaryListRow.fromDiary(d, null).title;
    final label = [
      formatDesktopFullDate(context, d.time),
      if (d.imageName.isNotEmpty)
        context.l10n.diary.recyclePurgeAttachment(
          photos: _photos(d.imageName.length),
        ),
    ].join(' · ');
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: MuiShape.rounded(theme.containerBorderRadius(.group)),
        color: theme.colors.fillSubtle,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: 2,
          children: [
            Text(
              title.isEmpty ? context.l10n.common.untitled : title,
              maxLines: 1,
              overflow: .ellipsis,
              style: theme.typography.bodyMedium.emphasized.text,
            ),
            Text(label, style: theme.typography.bodySmall.textMuted.tabular),
          ],
        ),
      ),
    );
  }

  Widget _actions(List<Diary> items) {
    final n = items.length;
    final enabled = n > 0 && !busy;
    final restore = MButton(
      label: multi
          ? context.l10n.diary.recycleRestoreCount(count: n)
          : context.l10n.diary.recycleRestore,
      icon: const Icon(LucideIcons.undo2),
      onPressed: enabled ? () => _apply(items) : null,
    );
    final delete = MButton(
      label: multi
          ? context.l10n.diary.recyclePurgeCount(count: n)
          : context.l10n.diary.recyclePurgeConfirm,
      variant: .dangerSubtle,
      icon: const Icon(LucideIcons.trash2),
      onPressed: enabled ? () => _apply(items, purge: true) : null,
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: multi ? .center : .end,
      children: multi ? [restore, delete] : [delete, restore],
    );
  }

  Widget _summary(List<Diary> items) {
    final typo = context.theme.typography;
    final count = items.fold<int>(0, (n, d) => n + d.imageName.length);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            spacing: 20,
            children: [
              Icon(
                LucideIcons.listChecks,
                size: 32,
                color: context.theme.colors.textMuted,
              ),
              Text(
                context.l10n.diary.selectedEntries(count: items.length),
                style: typo.titleMedium.emphasized.text,
              ),
              Text(
                [
                  if (count > 0) _photos(count),
                  context.l10n.diary.recycleBatchHint,
                ].join(' · '),
                textAlign: .center,
                style: typo.bodySmall.textMuted,
              ),
              if (items.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 224),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: items.length,
                    itemBuilder: (_, index) {
                      final d = items[index],
                          row = DiaryListRow.fromDiary(d, null);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          spacing: 8,
                          children: [
                            Expanded(
                              child: Text(
                                row.title.isEmpty
                                    ? context.l10n.common.untitled
                                    : row.title,
                                style: typo.bodyMedium.text,
                                maxLines: 1,
                                overflow: .ellipsis,
                              ),
                            ),
                            Text(
                              [
                                formatDesktopMonthDay(context, d.time),
                                if (row.imageCount > 0) _photos(row.imageCount),
                              ].join(' · '),
                              style: typo.bodySmall.textMuted,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              _actions(items),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview(Diary d) {
    final typo = context.theme.typography;
    return DesktopDiaryPreview(
      onOpenDiary: (id) => DesktopDiaryHostScope.of(context).open(id),
      key: ValueKey(d.id),
      diary: d,
      toolbar: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          spacing: 8,
          children: [
            Icon(
              LucideIcons.eye,
              size: 16,
              color: context.theme.colors.textMuted,
            ),
            Expanded(
              child: Text(
                context.l10n.diary.readOnlyPreview,
                style: typo.bodySmall.textMuted,
                maxLines: 1,
                overflow: .ellipsis,
              ),
            ),
            Expanded(flex: 4, child: _actions([d])),
          ],
        ),
      ),
      footer: Text(
        [
          context.l10n.diary.wordCount(
            count: TiptapContent.countCharacters(d.contentText),
          ),
          if (d.imageName.isNotEmpty) _photos(d.imageName.length),
          context.l10n.diary.recycleRestoreHint,
        ].join(' · '),
        style: typo.bodySmall.textMuted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final platform = theme.platform;
    final all = MKeys.primary(LogicalKeyboardKey.keyA, platform: platform);
    final restore = MKeys.primary(LogicalKeyboardKey.keyR, platform: platform);
    final delete = platform == TargetPlatform.windows
        ? const SingleActivator(LogicalKeyboardKey.delete, shift: true)
        : MKeys.primary(LogicalKeyboardKey.backspace, platform: platform);
    final places = ref.watch(placeMapProvider);
    ref.listen(recycleBinDiariesProvider, (_, next) {
      if (next.value case final list?) {
        checked.retainAll(list.map((d) => d.id));
        if (list.isEmpty) multi = false;
      }
    });
    return ref
        .watch(recycleBinDiariesProvider)
        .buildLoading(
          data: (items) {
            if (items.isEmpty) {
              return Column(
                crossAxisAlignment: .stretch,
                children: [
                  DesktopPaneHeader(title: context.l10n.diary.recycleTitle),
                  Expanded(
                    child: MEmptyState(
                      icon: LucideIcons.trash2,
                      title: context.l10n.diary.recycleEmpty,
                      description: context.l10n.diary.recycleEmptyHint,
                    ),
                  ),
                ],
              );
            }
            final active =
                items.where((d) => d.id == current).firstOrNull ?? items.first;
            final targets = multi
                ? items.where((d) => checked.contains(d.id)).toList()
                : [active];
            return CallbackShortcuts(
              bindings: {
                all: () => _select(items),
                restore: () => _apply(targets),
                delete: () => _apply(targets, purge: true),
                if (multi)
                  const SingleActivator(LogicalKeyboardKey.escape): _done,
              },
              child: Focus(
                focusNode: focus,
                autofocus: true,
                child: Row(
                  children: [
                    SizedBox(
                      width: 300,
                      child: Column(
                        children: [
                          DesktopPaneHeader(
                            title: multi
                                ? context.l10n.diary.selectedCount(
                                    count: targets.length,
                                  )
                                : context.l10n.diary.recycleTitle,
                            secondary: multi
                                ? null
                                : context.l10n.diary.timelineMonthCount(
                                    count: items.length,
                                  ),
                            actions: [
                              if (multi) ...[
                                MButton(
                                  label: context.l10n.common.selectAll,
                                  variant: .plain,
                                  onPressed: () => _select(items),
                                ),
                                MButton(
                                  label: context.l10n.common.done,
                                  variant: .tonal,
                                  onPressed: _done,
                                ),
                              ] else ...[
                                MIconButton(
                                  tooltip: context.l10n.diary.multiSelect,
                                  icon: const Icon(LucideIcons.listChecks),
                                  onPressed: () => _select([]),
                                ),
                                MButton(
                                  label: context.l10n.diary.recycleClearConfirm,
                                  variant: .link,
                                  foregroundColor: theme.colors.danger.text,
                                  onPressed: busy
                                      ? null
                                      : () => _apply(
                                          items,
                                          purge: true,
                                          clear: true,
                                        ),
                                ),
                              ],
                            ],
                          ),
                          Expanded(
                            child: ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              itemCount: items.length,
                              itemBuilder: (_, i) {
                                final d = items[i];
                                return DesktopDiaryTile(
                                  row: DiaryListRow.fromDiary(
                                    d,
                                    places[d.placeId]?.name,
                                  ),
                                  onTap: () => _tap(items, i),
                                  hoverAction: MIconButton(
                                    diameter: 22,
                                    tooltip: context.l10n.diary.recycleRestore,
                                    icon: const Icon(
                                      LucideIcons.undo2,
                                      size: 14,
                                    ),
                                    onPressed: busy ? null : () => _apply([d]),
                                  ),
                                  selected: !multi && d.id == active.id,
                                  multi: multi,
                                  checked: checked.contains(d.id),
                                  lines: 2,
                                  entries: [
                                    MMenuEntry(
                                      value: 'restore',
                                      label: context.l10n.diary.recycleRestore,
                                      icon: LucideIcons.undo2,
                                      shortcut: restore,
                                      onSelected: () => _apply([d]),
                                    ),
                                    MMenuEntry(
                                      value: 'multi',
                                      label: context.l10n.diary.multiSelect,
                                      icon: LucideIcons.listChecks,
                                      onSelected: () => _select([d]),
                                    ),
                                    const MMenuDivider(),
                                    MMenuEntry(
                                      value: 'purge',
                                      label:
                                          '${context.l10n.diary.recyclePurgeConfirm}…',
                                      icon: LucideIcons.trash2,
                                      shortcut: delete,
                                      isDestructive: true,
                                      onSelected: () =>
                                          _apply([d], purge: true),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const MDivider.vertical(),
                    Expanded(
                      child: multi ? _summary(targets) : _preview(active),
                    ),
                  ],
                ),
              ),
            );
          },
        );
  }
}
