import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/presentation/settings/memory_edit_sheet.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

class DesktopMemoryListPage extends ConsumerStatefulWidget {
  const DesktopMemoryListPage({super.key});
  @override
  ConsumerState<DesktopMemoryListPage> createState() =>
      _DesktopMemoryListState();
}

class _DesktopMemoryListState extends ConsumerState<DesktopMemoryListPage> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<MemoryEntry> get _matched =>
      filterMemories(ref.read(savedMemoriesProvider).value, _query);
  Future<void> _edit(MemoryEntry m) async {
    final edited = await MSheet.show<MemoryEntry>(
      context,
      width: 440,
      builder: (_) => MemoryEditSheet(entry: m),
    );
    if (edited == null || !mounted) return;
    await ref.read(savedMemoriesProvider.notifier).edit(edited);
  }

  Future<void> _forget(MemoryEntry m) async {
    final l10n = context.l10n;
    final ok = await MAlert.confirm(
      context,
      title: l10n.assistant.memoryDeleteTitle,
      message: l10n.assistant.memoryDeleteMessage(text: m.text),
      confirmLabel: l10n.common.delete,
      isDestructive: true,
      icon: LucideIcons.trash2,
    );
    if (!ok || !mounted) return;
    await ref.read(savedMemoriesProvider.notifier).forget(m.id);
  }

  Future<void> _clearAll() async {
    final l10n = context.l10n;
    final ok = await MAlert.confirm(
      context,
      title: l10n.assistant.memoryClearTitle,
      message: l10n.assistant.memoryClearMessage,
      confirmLabel: l10n.assistant.memoryClearConfirm,
      isDestructive: true,
      icon: LucideIcons.trash2,
    );
    if (!ok || !mounted) return;
    await ref.read(savedMemoriesProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final all = ref.watch(savedMemoriesProvider).value;
    ref.listen(savedMemoriesProvider, (_, next) {
      final entries = next.value;
      if (entries != null && entries.isEmpty) {
        _search.clear();
        _query = '';
      }
    });
    final matches = _matched;
    return DesktopSettingsPage(
      title: context.l10n.assistant.memoryTitle,
      parents: [context.l10n.app.servicesAssistant],
      action: all == null || all.isEmpty
          ? null
          : MButton(
              label: context.l10n.assistant.memoryClearConfirm,
              variant: .danger,
              icon: const Icon(LucideIcons.trash2, size: 16),
              onPressed: _clearAll,
            ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const .fromLTRB(8, 0, 8, 12),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 12,
              children: [
                Text(
                  context.l10n.assistant.memoryLede,
                  style: theme.typography.bodySmall.textMuted,
                ),
                if (all != null && all.isNotEmpty)
                  MField(
                    controller: _search,
                    hintText: context.l10n.assistant.searchMemoryCount(
                      count: all.length,
                    ),
                    leading: const Icon(LucideIcons.search, size: 16),
                    onChanged: (v) => setState(() => _query = v),
                  ),
              ],
            ),
          ),
        ),
        if (all == null)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else if (all.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: MEmptyState(
              icon: LucideIcons.brain,
              title: context.l10n.assistant.memoryEmpty,
              description: context.l10n.assistant.memoryEmptyDes,
            ),
          )
        else if (matches.isEmpty)
          SliverToBoxAdapter(
            child: Center(
              child: Text(
                context.l10n.assistant.memoryNoMatch,
                style: theme.typography.bodyMedium.textMuted,
              ),
            ),
          )
        else
          MSliverSettingGroup.builder(
            itemCount: matches.length,
            itemBuilder: (context, i) {
              final m = matches[i];
              void edit() => _edit(m);
              void remove() => _forget(m);
              return CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.delete): remove,
                },
                child: MListTile(
                  title: m.text,
                  subtitle:
                      '${memoryCategoryLabel(context, m.category)} · ${memoryMeta(context.l10n, m)}',
                  onTap: edit,
                  trailing: const Icon(LucideIcons.chevronRight),
                  hoverActions: [
                    MIconButton(
                      tooltip: context.l10n.common.delete,
                      icon: Icon(
                        LucideIcons.trash2,
                        size: 16,
                        color: theme.colors.danger.text,
                      ),
                      onPressed: remove,
                    ),
                  ],
                  contextMenu: [
                    MMenuEntry(
                      value: 'edit',
                      label: context.l10n.assistant.memoryEdit,
                      icon: LucideIcons.squarePen,
                      onSelected: edit,
                    ),
                    MMenuEntry(
                      value: 'delete',
                      label: context.l10n.common.delete,
                      icon: LucideIcons.trash2,
                      isDestructive: true,
                      onSelected: remove,
                      shortcut: const SingleActivator(
                        LogicalKeyboardKey.delete,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
