import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/presentation/provider_logo.dart';
import 'package:moodiary_components/desktop.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

part 'desktop_assistant_provider_list_page.dart';

class AssistantProviderListPage extends ConsumerStatefulWidget {
  const AssistantProviderListPage({super.key});

  @override
  ConsumerState<AssistantProviderListPage> createState() =>
      _AssistantProviderListPageState();
}

class _AssistantProviderListPageState
    extends ConsumerState<AssistantProviderListPage> {
  late final _repo = ref.read(llmProviderRepositoryProvider);

  List<LlmProvider> _providers = const [];
  Set<String> _withKey = const {};
  String _activeId = '';
  bool _loaded = false;
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = _repo.providerEvents.listen((_) => _load());
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final providers = await _repo.getAllProviders();
    final withKey = <String>{};
    for (final p in providers) {
      final key = await _repo.getKey(p.id);
      if (key != null && key.isNotEmpty) withKey.add(p.id);
    }
    if (!mounted) return;
    setState(() {
      _providers = providers;
      _withKey = withKey;
      _activeId = MoodiaryKVs.assistantActiveProviderId.get() ?? '';
      _loaded = true;
    });
  }

  Future<void> _setDefault(LlmProvider provider) async {
    MoodiaryKVs.assistantActiveProviderId.set(provider.id);
    if (mounted) setState(() => _activeId = provider.id);
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    final next = [..._providers];
    next.insert(newIndex, next.removeAt(oldIndex));
    setState(() => _providers = next);
    await _repo.reorderProviders([for (final p in next) p.id]);
  }

  Future<void> _delete(LlmProvider provider) async {
    final l10n = context.l10n;
    final affected = await ref
        .read(chatRepositoryProvider)
        .countSessionsByProvider(provider.id);
    if (!mounted) return;
    final message = [
      l10n.assistant.modelProviderDeleteContent(name: provider.name),
      if (affected > 0)
        l10n.assistant.modelProviderDeleteAffects(count: affected),
    ].join('\n');
    final ok = await MAlert.confirm(
      context,
      title: l10n.assistant.modelProviderDeleteTitle,
      message: message,
      confirmLabel: l10n.common.delete,
      isDestructive: true,
    );
    if (!ok) return;
    await _repo.deleteProvider(provider.id);
    toast.success(message: l10n.assistant.modelProviderDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MScaffold(
      appBar: MAppBar(title: Text(l10n.assistant.modelProviderTitle)),
      fab: MFab(
        heroTag: 'assistantProviderFab',
        onPressed: () => const AssistantProviderPickerRoute().push(context),
        icon: const Icon(LucideIcons.plus),
        label: Text(l10n.assistant.modelProviderAdd),
      ),
      body: !_loaded
          ? const MSpinner.page()
          : _providers.isEmpty
          ? MEmptyState(
              icon: LucideIcons.cloudOff,
              title: l10n.assistant.modelProviderEmptyTitle,
              description: l10n.assistant.modelProviderEmptyHint,
            )
          : MReorderableList(
              padding: const .fromLTRB(0, 8, 0, 88),
              onReorderItem: _onReorder,
              itemIds: [for (final item in _providers) item.id],
              itemBuilder: (context, index) {
                final p = _providers[index];
                return _ProviderCard(
                  provider: p,
                  isDefault: p.id == _activeId,
                  hasKey: _withKey.contains(p.id),
                  dragIndex: index,
                  onTap: () => _setDefault(p),
                  onEdit: () =>
                      AssistantProviderEditRoute(id: p.id).push(context),
                  onDelete: () => _delete(p),
                );
              },
            ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  final LlmProvider provider;
  final bool isDefault;
  final bool hasKey;
  final int dragIndex;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ProviderCard({
    required this.provider,
    required this.isDefault,
    required this.hasKey,
    required this.dragIndex,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const .fromLTRB(12, 4, 12, 4),
      child: MSurface.outlined(
        onTap: onTap,
        child: Padding(
          padding: const .fromLTRB(12, 12, 4, 12),
          child: Row(
            crossAxisAlignment: .center,
            children: [
              Padding(
                padding: const .only(right: 12),
                child: ProviderLogo(
                  logoUrl: ProviderLogo.urlOf(provider.presetId),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  mainAxisSize: .min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            provider.name,
                            maxLines: 1,
                            overflow: .ellipsis,
                            style: context.theme.typography.titleMedium.text,
                          ),
                        ),
                        if (isDefault) ...[
                          const SizedBox(width: 8),
                          MTag(
                            label: l10n.assistant.modelProviderDefault,
                            tone: .selected,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      provider.defaultModel,
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: context.theme.typography.bodySmall.textMuted,
                    ),
                    if (!hasKey) ...[
                      const SizedBox(height: 8),
                      MTag(
                        label: l10n.assistant.modelProviderNoKey,
                        tone: .danger,
                      ),
                    ],
                  ],
                ),
              ),
              MReorderHandle(
                index: dragIndex,
                child: Padding(
                  padding: const .symmetric(horizontal: 4, vertical: 12),
                  child: Icon(
                    LucideIcons.gripVertical,
                    size: 20,
                    color: scheme.textMuted,
                  ),
                ),
              ),
              MMenuButton<String>(
                tooltip: l10n.common.more,
                onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
                entries: [
                  MMenuEntry(
                    value: 'edit',
                    label: l10n.assistant.diaryEdit,
                    icon: LucideIcons.squarePen,
                  ),
                  MMenuEntry(
                    value: 'delete',
                    label: l10n.common.delete,
                    icon: LucideIcons.trash2,
                    isDestructive: true,
                  ),
                ],
                child: Padding(
                  padding: const .all(12),
                  child: Icon(
                    LucideIcons.ellipsisVertical,
                    color: scheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
