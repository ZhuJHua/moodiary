import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/data/assistant_backends.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/presentation/widget/assistant_tool_ui.dart';
import 'package:moodiary_assistant/src/presentation/widget/permission_mode_sheet.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import 'assistant_memory_tile.dart';

class MobileAssistantSettingPage extends ConsumerWidget {
  const MobileAssistantSettingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(kvValueProvider(MoodiaryKVs.assistantEnabled));
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.assistant.settingTitle)),
      body: Padding(
        padding: const .symmetric(horizontal: 8.0),
        child: CustomScrollView(
          slivers: [
            MSliverSettingGroup(
              children: [
                MListTile.switchTile(
                  leading: const Icon(LucideIcons.bot),
                  title: context.l10n.assistant.enableAssistant,
                  subtitle: enabled
                      ? null
                      : context.l10n.assistant.entryPointsHidden,
                  value: enabled,
                  onChanged: MoodiaryKVs.assistantEnabled.set,
                ),
              ],
            ),
            SliverOpacity(
              opacity: enabled ? 1 : context.theme.states.disabledOpacity,
              sliver: SliverIgnorePointer(
                ignoring: !enabled,
                sliver: ExcludeFocus(
                  excluding: !enabled,
                  child: const SliverMainAxisGroup(
                    slivers: [
                      _ProviderSection(),
                      _PersonalSection(),
                      _ToolSection(),
                    ],
                  ),
                ),
              ),
            ),
            SliverGap(context.safeBottom),
          ],
        ),
      ),
    );
  }
}

class _ProviderSection extends StatelessWidget {
  const _ProviderSection();

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
      title: context.l10n.assistant.modelProviderTitle,
      children: const [_ProviderEntryTile()],
    );
  }
}

class _ProviderEntryTile extends ConsumerWidget {
  const _ProviderEntryTile();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final list = ref.watch(configuredProvidersProvider).value;
    final id = ref.watch(
      kvValueProvider(MoodiaryKVs.assistantActiveProviderId),
    );
    final active = defaultProviderOf(list ?? const [], id);
    final subtitle = list == null
        ? l10n.assistant.providerEntryLoading
        : active == null
        ? l10n.assistant.providerEntryEmpty
        : '${active.name} · ${active.defaultModel}';
    return MListTile(
      title: l10n.assistant.modelProviderTitle,
      subtitle: subtitle,
      leading: const Icon(LucideIcons.cloud),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: () => const AssistantProvidersRoute().push(context),
    );
  }
}

class _PersonalSection extends ConsumerWidget {
  const _PersonalSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notes = ref.watch(assistantNotesProvider).trim();
    return MSliverSettingGroup(
      title: l10n.assistant.personalSectionTitle,
      children: [
        MListTile(
          title: l10n.assistant.notesTitle,
          subtitle: notes.isEmpty
              ? l10n.assistant.notesEmpty
              : notes.split('\n').first,
          leading: const Icon(LucideIcons.notebookPen),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => const AssistantNotesRoute().push(context),
        ),
        const AssistantMemoryTile(),
      ],
    );
  }
}

class _ToolSection extends ConsumerWidget {
  const _ToolSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return SliverMainAxisGroup(
      slivers: [
        MSliverSettingGroup(
          title: l10n.assistant.tool,
          children: [
            MListTile.select<AssistantPermissionMode>(
              title: l10n.assistant.permissionTitle,
              leading: const Icon(LucideIcons.shieldCheck),
              value: AssistantPermissionMode.fromId(
                ref.watch(kvValueProvider(MoodiaryKVs.assistantPermissionMode)),
              ),
              options: [
                for (final mode in AssistantPermissionMode.values)
                  MSelectOption(
                    value: mode,
                    label: permissionModeLabel(l10n, mode),
                    subtitle: permissionModeDescription(l10n, mode),
                  ),
              ],
              onChanged: (mode) =>
                  MoodiaryKVs.assistantPermissionMode.set(mode.id),
            ),
            for (final tool in AssistantTool.values) _toolTile(context, tool),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const .fromLTRB(16, 8, 16, 0),
            child: Text(
              l10n.assistant.toolSectionNote,
              style: context.theme.typography.bodySmall.textMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _toolTile(BuildContext context, AssistantTool tool) {
    final display = assistantToolDisplay(context, tool);
    return MListTile(
      leading: Icon(display.icon),
      title: display.title,
      subtitle: display.description,
    );
  }
}
