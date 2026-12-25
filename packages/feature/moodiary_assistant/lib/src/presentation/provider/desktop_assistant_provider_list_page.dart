import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/data/assistant_backends.dart';
import 'package:moodiary_assistant/src/presentation/widget/provider_logo.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class DesktopAssistantProviderListPage extends ConsumerStatefulWidget {
  const DesktopAssistantProviderListPage({super.key});
  @override
  ConsumerState<DesktopAssistantProviderListPage> createState() =>
      _DesktopProviderListState();
}

class _DesktopProviderListState
    extends ConsumerState<DesktopAssistantProviderListPage> {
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
    final hasLocal = ref.watch(localAssistantProvider) != null;
    final configured = ref.watch(configuredProvidersProvider).value ?? const [];
    final installed = configured
        .where((p) => p.id == localProviderId)
        .firstOrNull;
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

    final theme = context.theme;
    final a = context.l10n.assistant;
    final stalePinnedDefault =
        activeId.isNotEmpty &&
        ref.watch(assistantBackendsProvider).keepsChats(activeId) &&
        !configured.any((p) => p.id == activeId);
    final active = stalePinnedDefault
        ? null
        : defaultProviderOf(configured, activeId);
    final dividerIndent = MListTile.leadingTextInsetOf(context);
    return DesktopSettingsPage(
      title: a.modelProviderTitle,
      parents: [context.l10n.app.servicesAssistant],
      action: MButton(
        variant: .tonal,
        label: a.modelProviderAdd,
        icon: const Icon(LucideIcons.plus, size: 16),
        onPressed: () => const AssistantProviderPickerRoute().push(context),
      ),
      slivers: [
        if (configured.length > 1 ||
            (configured.length == 1 && stalePinnedDefault))
          SliverToBoxAdapter(
            child: MListGroup(
              children: [
                MListTile.select<LlmProvider>(
                  title: a.defaultProvider,
                  value: active,
                  options: [
                    for (final p in configured)
                      MSelectOption(
                        value: p,
                        label: p.name,
                        subtitle: p.defaultModel,
                      ),
                  ],
                  onChanged: actions.setDefault,
                ),
                MListHeader(title: a.providers),
              ],
            ),
          ),
        if (hasLocal)
          MSliverSettingGroup(
            showLeadingIcons: true,
            children: [
              MListTile(
                leading: const Icon(LucideIcons.laptop, size: 18),
                title: a.localModels,
                subtitle: installed?.defaultModel ?? a.localNoChatModel,
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: () => const LocalModelsRoute().push(context),
              ),
            ],
          ),
        if (entries == null)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else if (!hasLocal && providers.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: MEmptyState(
              icon: LucideIcons.cloudOff,
              title: a.modelProviderEmptyTitle,
            ),
          )
        else if (providers.isNotEmpty) ...[
          if (hasLocal)
            SliverToBoxAdapter(child: MListDivider(indent: dividerIndent)),
          MSliverReorderableSettingGroup<LlmProvider>(
            reorderable: providers.length > 1,
            dividerIndent: dividerIndent,
            items: providers,
            onReorder: actions.reorder,
            itemBuilder: (context, p, handle) {
              final endpoint = Uri.tryParse(p.baseUrl);
              final local =
                  endpoint != null &&
                  const {
                    'localhost',
                    '127.0.0.1',
                    '::1',
                  }.contains(endpoint.host);
              void edit() => AssistantProviderEditRoute(id: p.id).push(context);
              void remove() => _delete(p);
              return CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.delete): remove,
                },
                child: MListTile(
                  leading: ProviderLogo(
                    logoUrl: ProviderLogo.urlOf(p.presetId),
                    size: 18,
                  ),
                  title: p.name,
                  subtitle: local
                      ? '${p.defaultModel} · ${endpoint.authority}'
                      : p.defaultModel,
                  onTap: edit,
                  contextMenu: [
                    MMenuEntry(
                      value: 'edit',
                      label: a.diaryEdit,
                      icon: LucideIcons.squarePen,
                      onSelected: edit,
                    ),
                    MMenuEntry(
                      value: 'delete',
                      label: context.l10n.common.delete,
                      icon: LucideIcons.trash2,
                      onSelected: remove,
                      isDestructive: true,
                      shortcut: const SingleActivator(
                        LogicalKeyboardKey.delete,
                      ),
                    ),
                  ],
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
                  secondaryTrailing: withKey.contains(p.id)
                      ? null
                      : Text(
                          a.modelProviderNoKey,
                          style: theme.typography.bodySmall.dangerText,
                        ),
                  trailing: Row(
                    mainAxisSize: .min,
                    children: [
                      if (providers.length > 1) handle,
                      const Icon(LucideIcons.chevronRight),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}
