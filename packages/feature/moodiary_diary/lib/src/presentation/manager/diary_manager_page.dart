import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_controller.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

class DiaryManagerPage extends ConsumerStatefulWidget {
  const DiaryManagerPage({super.key});

  @override
  ConsumerState<DiaryManagerPage> createState() => _DiaryManagerPageState();
}

class _DiaryManagerPageState extends ConsumerState<DiaryManagerPage> {
  String? _categoryFilter;
  final _selected = <String>{};
  bool _deleting = false;

  @override
  Widget build(BuildContext context) {
    final provider = diaryControllerProvider(categoryId: _categoryFilter);
    final async = ref.watch(provider);
    final categories = ref.watch(orderedCategoriesProvider);

    return MScaffold(
      appBar: MAppBar(
        title: Text(
          _selected.isEmpty
              ? context.l10n.diary.managerTitle
              : context.l10n.diary.managerSelected(count: _selected.length),
        ),
        actions: [
          if (_selected.isNotEmpty)
            MIconButton(
              tooltip: context.l10n.diary.managerBatchRecycle,
              icon: const Icon(LucideIcons.trash2),
              onPressed: _deleting ? null : () => _onBatchSoftDelete(provider),
            ),
        ],
      ),
      body: Column(
        children: [
          _FilterBar(
            current: _categoryFilter,
            categoriesAsync: categories,
            onChanged: (id) => setState(() {
              _categoryFilter = id;
              _selected.clear();
            }),
          ),
          Expanded(
            child: async.buildLoading(
              data: (page) {
                final diaries = page.items;
                if (diaries.isEmpty) {
                  return Center(child: Text(context.l10n.diary.managerEmpty));
                }
                return ListView.separated(
                  itemBuilder: (context, index) {
                    final d = diaries[index];
                    final preview = diarySnippet(
                      d.heading.isNotEmpty ? d.heading : d.contentPreview,
                      maxChars: 48,
                    );
                    final date = TimeFormat.listDateTime(d.time);
                    final picked = _selected.contains(d.id);
                    return MListTile.checkbox(
                      value: picked,
                      titleWidget: Text(
                        preview.isEmpty ? date : preview,
                        maxLines: 1,
                        overflow: .ellipsis,
                      ),
                      subtitle: preview.isEmpty ? null : date,
                      onChanged: (v) {
                        setState(() {
                          if (v) {
                            _selected.add(d.id);
                          } else {
                            _selected.remove(d.id);
                          }
                        });
                      },
                    );
                  },
                  separatorBuilder: (_, _) => const MDivider(space: 0),
                  itemCount: diaries.length,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onBatchSoftDelete(DiaryControllerProvider provider) async {
    if (_deleting) return;
    final picked = _selected.toSet();
    if (picked.isEmpty) return;
    final repository = ref.read(diaryRepositoryProvider);
    final snackbarContext =
        Navigator.maybeOf(context, rootNavigator: true)?.overlay?.context ??
        context;
    final undoLabel = context.l10n.common.undo;
    setState(() => _deleting = true);
    final List<String> moved;
    try {
      moved = await ref.read(provider.notifier).softDeleteByIds(picked);
    } finally {
      if (mounted) {
        setState(() {
          _deleting = false;
          _selected.removeAll(picked);
        });
      } else {
        _deleting = false;
        _selected.removeAll(picked);
      }
    }
    if (moved.isEmpty) {
      if (!mounted) return;
      toast.info(
        message: l10n.diary.managerRecycled(done: 0, total: picked.length),
      );
      return;
    }
    if (!snackbarContext.mounted) return;
    MSnackbar.show(
      snackbarContext,
      message: l10n.diary.managerRecycled(
        done: moved.length,
        total: picked.length,
      ),
      icon: LucideIcons.trash2,
      action: MSnackbarAction(
        label: undoLabel,
        onPressed: () async {
          final result = await restoreDiariesByIds(repository, moved);
          if (result.failed == 0 &&
              (result.restored > 0 || result.alreadyVisible > 0)) {
            toast.success(message: l10n.diary.recycleRestored);
          } else if (result.restored > 0) {
            toast.error(
              message: l10n.diary.recycleRestorePartial(
                restored: result.restored,
                failed: result.failed,
              ),
            );
          } else {
            toast.error(message: l10n.diary.recycleRestoreFailed);
          }
        },
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final String? current;
  final AsyncValue categoriesAsync;
  final void Function(String?) onChanged;

  const _FilterBar({
    required this.current,
    required this.categoriesAsync,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: categoriesAsync.maybeWhen(
        data: (cats) => ListView(
          scrollDirection: .horizontal,
          padding: const .symmetric(horizontal: 12, vertical: 8),
          children: [
            MChip(
              label: context.l10n.diary.managerAll,
              selected: current == null,
              onTap: () => onChanged(null),
            ),
            const SizedBox(width: 8),
            for (final c in cats) ...[
              MChip(
                label: c.categoryName,
                selected: current == c.id,
                onTap: () => onChanged(c.id),
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
        orElse: () => const SizedBox.shrink(),
      ),
    );
  }
}
