import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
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
    final active =
        providers.where((p) => p.id == activeId).firstOrNull ??
        providers.firstOrNull;
    return DesktopSettingsPage(
      title: context.l10n.assistant.modelProviderTitle,
      parents: [context.l10n.app.servicesAssistant],
      action: MButton(
        variant: .tonal,
        label: context.l10n.assistant.modelProviderAdd,
        icon: const Icon(LucideIcons.plus, size: 16),
        onPressed: () => const AssistantProviderPickerRoute().push(context),
      ),
      slivers: [
        if (entries == null)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else if (providers.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: MEmptyState(
              icon: LucideIcons.cloudOff,
              title: context.l10n.assistant.modelProviderEmptyTitle,
            ),
          )
        else ...[
          MSliverReorderableSettingGroup<LlmProvider>(
            title: context.l10n.common.configured,
            first: true,
            reorderable: providers.length > 1,
            alwaysShowHandle: providers.length > 1,
            dividerIndent: MListTile.leadingTextInsetOf(context),
            trailing: providers.length > 1
                ? Text(
                    context.l10n.assistant.sortOrderHint(
                      key: theme.platform == TargetPlatform.macOS
                          ? '⌥'
                          : 'Alt+',
                    ),
                    style: theme.typography.bodySmall.textMuted,
                  )
                : null,
            items: providers,
            onReorder: actions.reorder,
            itemBuilder: (context, p, handle) {
              final canSort = providers.length > 1;
              final current = p == active;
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
              void activate() => actions.setDefault(p);
              return CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.delete): remove,
                  if (!current)
                    const SingleActivator(LogicalKeyboardKey.keyD, alt: true):
                        activate,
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
                      label: context.l10n.assistant.diaryEdit,
                      icon: LucideIcons.squarePen,
                      onSelected: edit,
                    ),
                    if (!current)
                      MMenuEntry(
                        value: 'default',
                        label: context.l10n.assistant.makeDefault,
                        icon: LucideIcons.check,
                        onSelected: activate,
                        shortcut: const SingleActivator(
                          LogicalKeyboardKey.keyD,
                          alt: true,
                        ),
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
                    if (!current)
                      MButton(
                        label: context.l10n.assistant.makeDefault,
                        variant: .plain,
                        size: .small,
                        onPressed: activate,
                      ),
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
                  trailing: canSort ? handle : null,
                  replaceSecondaryOnHover: true,
                  secondaryTrailing: Row(
                    mainAxisSize: .min,
                    spacing: 6,
                    children: [
                      if (current) ...[
                        const Icon(LucideIcons.check, size: 14),
                        Text(
                          context.l10n.assistant.modelProviderDefault,
                          style: theme.typography.bodySmall.text,
                        ),
                      ],
                      if (!withKey.contains(p.id))
                        Text(
                          context.l10n.assistant.modelProviderNoKey,
                          style: theme.typography.bodySmall.dangerText,
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const .all(8),
              child: Text(
                context.l10n.assistant.providerKeysHint,
                style: theme.typography.bodySmall.textMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
