import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/presentation/widget/permission_mode_sheet.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import 'assistant_memory_tile.dart';

class DesktopAssistantSettingPage extends ConsumerWidget {
  const DesktopAssistantSettingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(kvValueProvider(MoodiaryKVs.assistantEnabled));
    return DesktopSettingsPage(
      title: context.l10n.app.servicesAssistant,
      slivers: [
        SliverToBoxAdapter(
          child: MListGroup(
            children: [
              MListHeader(first: true, title: context.l10n.app.sectionGeneral),
              MListTile.switchTile(
                title: context.l10n.assistant.enableAssistant,
                value: enabled,
                subtitle: enabled
                    ? null
                    : context.l10n.assistant.entryPointsHidden,
                onChanged: MoodiaryKVs.assistantEnabled.set,
              ),
              ExcludeFocus(
                excluding: !enabled,
                child: IgnorePointer(
                  ignoring: !enabled,
                  child: Opacity(
                    opacity: enabled ? 1 : context.theme.states.disabledOpacity,
                    child: _settings(context, ref),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _settings(BuildContext context, WidgetRef ref) {
    final type = context.theme.typography;
    final notes = ref.watch(assistantNotesProvider).trim();
    final activeId = ref.watch(
      kvValueProvider(MoodiaryKVs.assistantActiveProviderId),
    );
    final mode = AssistantPermissionMode.fromId(
      ref.watch(kvValueProvider(MoodiaryKVs.assistantPermissionMode)),
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        FutureBuilder(
          future: ref.watch(configuredProvidersProvider.future),
          builder: (context, result) {
            final list = result.data;
            final active =
                list?.where((p) => p.id == activeId).firstOrNull ??
                list?.firstOrNull;
            return MListTile(
              title: context.l10n.assistant.modelProviderTitle,
              subtitle: result.hasError
                  ? context.l10n.common.loadFailed
                  : list == null
                  ? context.l10n.assistant.providerEntryLoading
                  : active == null
                  ? context.l10n.assistant.providerEntryEmpty
                  : '${active.name} · ${active.defaultModel}',
              secondaryTrailing: list == null
                  ? null
                  : Text(
                      context.l10n.assistant.providerCount(count: list.length),
                      style: type.bodyMedium.textMuted,
                    ),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => const AssistantProvidersRoute().push(context),
            );
          },
        ),
        MListHeader(title: context.l10n.assistant.personalSectionTitle),
        MListGroup(
          children: [
            MListTile(
              title: context.l10n.assistant.notesTitle,
              subtitleWidget: Text(
                notes.isEmpty
                    ? context.l10n.assistant.notesEmpty
                    : notes.split('\n').first,
                maxLines: 1,
                overflow: .ellipsis,
                style: type.bodySmall.textMuted,
              ),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => const AssistantNotesRoute().push(context),
            ),
            const AssistantMemoryTile(),
          ],
        ),
        MListHeader(title: context.l10n.assistant.tool),
        MListGroup(
          children: [
            MListTile.select<AssistantPermissionMode>(
              title: context.l10n.assistant.permissionTitle,
              value: mode,
              options: [
                for (final m in AssistantPermissionMode.values)
                  MSelectOption(
                    value: m,
                    label: permissionModeLabel(context.l10n, m),
                    subtitle: permissionModeDescription(context.l10n, m),
                  ),
              ],
              onChanged: (m) => MoodiaryKVs.assistantPermissionMode.set(m.id),
            ),
            MListTile(
              title: context.l10n.assistant.builtInTools,
              secondaryTrailing: Text(
                context.l10n.assistant.availableToolsCount(
                  count: AssistantTool.values.length,
                ),
                style: type.bodyMedium.textMuted,
              ),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => const AssistantToolsRoute().push(context),
            ),
          ],
        ),
        Padding(
          padding: const .all(8),
          child: Text(
            context.l10n.assistant.toolSectionNote,
            style: type.bodySmall.textMuted,
          ),
        ),
      ],
    );
  }
}
