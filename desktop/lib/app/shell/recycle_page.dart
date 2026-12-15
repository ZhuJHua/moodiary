import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import 'desktop_dates.dart';
import 'diary_preview.dart';
import 'diary_workspace.dart';

class DesktopRecyclePage extends ConsumerStatefulWidget {
  const DesktopRecyclePage({super.key});
  @override
  ConsumerState<DesktopRecyclePage> createState() => _RecycleState();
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
    final t = context.l10n;
    try {
      if (purge) {
        final single = items.length == 1 && !clear;
        final confirmed = await MAlert.confirm(
          context,
          isDestructive: true,
          title: clear ? t.diary.recycleClearTitle : t.diary.recyclePurgeTitle,
          message: clear
              ? t.diary.recycleClearMessage(count: items.length)
              : single
              ? t.diary.recyclePurgeMessage
              : t.desktop.purgeMany(count: items.length),
          confirmLabel: clear
              ? t.diary.recycleClearConfirm
              : t.diary.recyclePurgeConfirm,
          content: single ? _object(items.single) : null,
        );
        if (!mounted || !confirmed) return;
      }
      final bin = ref.read(recycleBinDiariesProvider.notifier);
      var successes = 0;
      for (final item in items) {
        if (purge
            ? await bin.permanentDelete(item.id)
            : await bin.restore(item)) {
          successes++;
        }
      }
      if (!mounted) return;
      if (successes == items.length) {
        toast.success(
          message: clear
              ? t.diary.recycleCleared(count: successes)
              : purge
              ? t.diary.recyclePurged
              : t.diary.recycleRestored,
        );
        _done();
      } else {
        toast.error(
          message: purge
              ? t.diary.recyclePurgeFailed
              : successes == 0
              ? t.diary.recycleRestoreFailed
              : t.diary.recycleRestorePartial(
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
    final t = context.l10n, theme = context.theme;
    final title = DiaryListRow.fromDiary(d, null).title;
    final label = [
      formatDesktopFullDate(context, d.time),
      if (d.imageName.isNotEmpty)
        t.desktop.purgeAttachment(photos: _photos(d.imageName.length)),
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
              title.isEmpty ? t.common.untitled : title,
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
    final t = context.l10n, n = items.length;
    final enabled = n > 0 && !busy;
    final restore = MButton(
      label: multi ? t.desktop.restoreCount(count: n) : t.diary.recycleRestore,
      icon: const Icon(LucideIcons.undo2),
      onPressed: enabled ? () => _apply(items) : null,
    );
    final delete = DecoratedBox(
      decoration: MuiShape.decoration(
        borderRadius: BorderRadius.circular(
          MuiRadius.forHeight(context.theme.density.controlMd),
        ),
        color: context.theme.colors.danger.subtle,
      ),
      child: MButton(
        label: multi
            ? t.desktop.purgeCount(count: n)
            : t.diary.recyclePurgeConfirm,
        variant: .danger,
        icon: const Icon(LucideIcons.trash2),
        onPressed: enabled ? () => _apply(items, purge: true) : null,
      ),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: .center,
      children: multi ? [restore, delete] : [delete, restore],
    );
  }

  Widget _summary(List<Diary> items) {
    final t = context.l10n, typo = context.theme.typography;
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
                t.desktop.selectedEntries(count: items.length),
                style: typo.titleMedium.emphasized.text,
              ),
              Text(
                [
                  if (count > 0) _photos(count),
                  t.desktop.batchHint,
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
                                    ? t.common.untitled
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
    final t = context.l10n, typo = context.theme.typography;
    return DesktopDiaryPreview(
      key: ValueKey(d.id),
      diary: d,
      toolbar: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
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
                t.desktop.readOnly,
                style: typo.bodySmall.textMuted,
                maxLines: 1,
                overflow: .ellipsis,
              ),
            ),
            Flexible(flex: 4, child: _actions([d])),
          ],
        ),
      ),
      footer: Text(
        [
          t.diary.wordCount(
            count: TiptapContent.countCharacters(d.contentText),
          ),
          if (d.imageName.isNotEmpty) _photos(d.imageName.length),
          t.desktop.restoreHint,
        ].join(' · '),
        style: typo.bodySmall.textMuted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n, theme = context.theme, typo = theme.typography;
    final platform = theme.platform;
    final all = MKeys.primary(LogicalKeyboardKey.keyA, platform: platform);
    final restore = MKeys.primary(LogicalKeyboardKey.keyR, platform: platform);
    final delete = MKeys.primary(
      platform == TargetPlatform.macOS
          ? LogicalKeyboardKey.backspace
          : LogicalKeyboardKey.delete,
      platform: platform,
    );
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Text(
                      t.diary.recycleTitle,
                      style: typo.titleMedium.emphasized.text,
                    ),
                  ),
                  Expanded(
                    child: MEmptyState(
                      icon: LucideIcons.trash2,
                      title: t.diary.recycleEmpty,
                      description: t.desktop.recycleEmptyHint,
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
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
                            child: Row(
                              spacing: 6,
                              children: [
                                Expanded(
                                  child: Text(
                                    multi
                                        ? t.desktop.selectedCount(
                                            count: targets.length,
                                          )
                                        : t.diary.recycleTitle,
                                    style: typo.titleMedium.emphasized.text,
                                    maxLines: 1,
                                    overflow: .ellipsis,
                                  ),
                                ),
                                if (multi) ...[
                                  MButton(
                                    label: t.desktop.selectAll,
                                    variant: .plain,
                                    onPressed: () => _select(items),
                                  ),
                                  MButton(
                                    label: t.desktop.done,
                                    variant: .tonal,
                                    onPressed: _done,
                                  ),
                                ] else ...[
                                  Text(
                                    t.diary.timelineMonthCount(
                                      count: items.length,
                                    ),
                                    style: typo.bodySmall.textMuted,
                                  ),
                                  MIconButton(
                                    tooltip: t.desktop.multiSelect,
                                    icon: const Icon(LucideIcons.listChecks),
                                    onPressed: () => _select([]),
                                  ),
                                  MButton(
                                    label: t.diary.recycleClearConfirm,
                                    variant: .plain,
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
                                    tooltip: t.diary.recycleRestore,
                                    icon: const Icon(
                                      LucideIcons.undo2,
                                      size: 14,
                                    ),
                                    onPressed: busy ? null : () => _apply([d]),
                                  ),
                                  selected: !multi && d.id == active.id,
                                  multi: multi,
                                  checked: checked.contains(d.id),
                                  lines: multi ? 1 : 2,
                                  entries: [
                                    MMenuEntry(
                                      value: 'restore',
                                      label: t.diary.recycleRestore,
                                      icon: LucideIcons.undo2,
                                      shortcut: restore,
                                      onSelected: () => _apply([d]),
                                    ),
                                    MMenuEntry(
                                      value: 'multi',
                                      label: t.desktop.multiSelect,
                                      icon: LucideIcons.listChecks,
                                      onSelected: () => _select([d]),
                                    ),
                                    const MMenuDivider(),
                                    MMenuEntry(
                                      value: 'purge',
                                      label: '${t.diary.recyclePurgeConfirm}…',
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
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              multi
                                  ? t.desktop.selectionHint(
                                      key: MKeys.label(all, platform: platform),
                                    )
                                  : t.desktop.recycleHint,
                              style: typo.bodySmall.textMuted,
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
