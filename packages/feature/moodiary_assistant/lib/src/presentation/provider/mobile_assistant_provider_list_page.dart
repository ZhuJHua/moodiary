import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/presentation/widget/provider_logo.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class MobileAssistantProviderListPage extends ConsumerStatefulWidget {
  const MobileAssistantProviderListPage({super.key});

  @override
  ConsumerState<MobileAssistantProviderListPage> createState() =>
      _MobileAssistantProviderListPageState();
}

class _MobileAssistantProviderListPageState
    extends ConsumerState<MobileAssistantProviderListPage> {
  Future<void> _delete(LlmProvider provider) async {
    final l10n = context.l10n;
    final affected = await ref
        .read(providerListProvider.notifier)
        .affectedSessions(provider.id);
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
    if (!ok || !mounted) return;
    await ref.read(providerListProvider.notifier).delete(provider.id);
    toast.success(message: l10n.assistant.modelProviderDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(providerListProvider).value;
    final actions = ref.read(providerListProvider.notifier);
    final providers = [
      if (entries != null)
        for (final e in entries) e.provider,
    ];
    final withKey = {
      if (entries != null)
        for (final e in entries)
          if (e.hasKey) e.provider.id,
    };
    final activeId = ref.watch(
      kvValueProvider(MoodiaryKVs.assistantActiveProviderId),
    );

    final l10n = context.l10n;
    return MScaffold(
      appBar: MAppBar(title: Text(l10n.assistant.modelProviderTitle)),
      fab: MFab(
        heroTag: 'assistantProviderFab',
        onPressed: () => const AssistantProviderPickerRoute().push(context),
        icon: const Icon(LucideIcons.plus),
        label: Text(l10n.assistant.modelProviderAdd),
      ),
      body: entries == null
          ? const MSpinner.page()
          : providers.isEmpty
          ? MEmptyState(
              icon: LucideIcons.cloudOff,
              title: l10n.assistant.modelProviderEmptyTitle,
              description: l10n.assistant.modelProviderEmptyHint,
            )
          : MReorderableList(
              padding: const .fromLTRB(0, 8, 0, 88),
              onReorderItem: actions.reorder,
              itemIds: [for (final item in providers) item.id],
              itemBuilder: (context, index) {
                final p = providers[index];
                return _ProviderCard(
                  provider: p,
                  isDefault: p.id == activeId,
                  hasKey: withKey.contains(p.id),
                  dragIndex: index,
                  onTap: () => actions.setDefault(p),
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
