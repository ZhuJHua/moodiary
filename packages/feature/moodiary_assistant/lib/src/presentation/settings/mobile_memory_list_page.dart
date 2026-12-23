import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/presentation/settings/memory_edit_sheet.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

const int _kSearchThreshold = 6;

class MobileMemoryListPage extends ConsumerStatefulWidget {
  const MobileMemoryListPage({super.key});

  @override
  ConsumerState<MobileMemoryListPage> createState() =>
      _MobileMemoryListPageState();
}

class _MobileMemoryListPageState extends ConsumerState<MobileMemoryListPage> {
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
    final l10n = context.l10n;
    final all = ref.watch(savedMemoriesProvider).value;
    ref.listen(savedMemoriesProvider, (_, next) {
      final entries = next.value;
      if (entries != null && entries.length <= _kSearchThreshold) {
        _search.clear();
        _query = '';
      }
    });
    return MScaffold(
      appBar: MAppBar(
        title: Text(l10n.assistant.memoryTitle),
        actions: [
          if (all != null && all.isNotEmpty)
            MMenuButton<String>(
              tooltip: l10n.common.more,
              onSelected: (_) => _clearAll(),
              entries: [
                MMenuEntry(
                  value: 'clear',
                  label: l10n.assistant.memoryClearConfirm,
                  icon: LucideIcons.trash2,
                  isDestructive: true,
                ),
              ],
              child: const Padding(
                padding: .all(12),
                child: Icon(LucideIcons.ellipsisVertical),
              ),
            ),
        ],
      ),
      body: all == null
          ? const MSpinner.page()
          : Column(
              children: [
                Padding(
                  padding: const .fromLTRB(16, 0, 16, 10),
                  child: Text(
                    l10n.assistant.memoryLede,
                    style: context.theme.typography.bodySmall.textMuted,
                  ),
                ),
                if (all.isEmpty)
                  Expanded(
                    child: Padding(
                      padding: const .symmetric(horizontal: 40),
                      child: MEmptyState(
                        icon: LucideIcons.brain,
                        title: l10n.assistant.memoryEmpty,
                        description: l10n.assistant.memoryEmptyDes,
                      ),
                    ),
                  )
                else ...[
                  if (all.length > _kSearchThreshold)
                    Padding(
                      padding: const .fromLTRB(12, 2, 12, 6),
                      child: MField(
                        controller: _search,
                        hintText: l10n.assistant.memorySearchHint,
                        trailing: const Icon(LucideIcons.search),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                  Expanded(child: _buildList()),
                ],
              ],
            ),
    );
  }

  Widget _buildList() {
    final l10n = context.l10n;
    final matched = _matched;
    if (matched.isEmpty) {
      return Center(
        child: Text(
          l10n.assistant.memoryNoMatch,
          style: context.theme.typography.bodyMedium.textMuted,
        ),
      );
    }
    return ListView(
      padding: const .fromLTRB(12, 4, 12, 32),
      children: [for (final m in matched) _tile(m)],
    );
  }

  Widget _tile(MemoryEntry m) =>
      _MemoryTile(entry: m, onEdit: () => _edit(m), onForget: () => _forget(m));
}

class _MemoryTile extends StatelessWidget {
  final MemoryEntry entry;
  final VoidCallback onEdit;
  final VoidCallback onForget;

  const _MemoryTile({
    required this.entry,
    required this.onEdit,
    required this.onForget,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.theme.colors;
    final typography = context.theme.typography;
    return MSurface(
      margin: const .symmetric(vertical: 4),
      onTap: onEdit,
      child: Padding(
        padding: const .fromLTRB(16, 14, 8, 12),
        child: Row(
          crossAxisAlignment: .start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  Text(entry.text, style: typography.bodyMedium.text),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      MTag(label: memoryCategoryLabel(context, entry.category)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          switch (memorySourceLabel(l10n, entry.source)) {
                            final source? => l10n.assistant.memoryMeta(
                              date: TimeFormat.monthDay(entry.updatedAt),
                              source: source,
                            ),
                            null => TimeFormat.monthDay(entry.updatedAt),
                          },
                          maxLines: 1,
                          overflow: .ellipsis,
                          style: typography.labelSmall.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            MMenuButton<String>(
              tooltip: l10n.common.more,
              onSelected: (key) {
                switch (key) {
                  case 'edit':
                    onEdit();
                  case 'forget':
                    onForget();
                }
              },
              entries: [
                MMenuEntry(
                  value: 'edit',
                  label: l10n.assistant.memoryEdit,
                  icon: LucideIcons.squarePen,
                ),
                MMenuEntry(
                  value: 'forget',
                  label: l10n.common.delete,
                  icon: LucideIcons.trash2,
                  isDestructive: true,
                ),
              ],
              child: Padding(
                padding: const .all(12),
                child: Icon(
                  LucideIcons.ellipsisVertical,
                  color: colors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
