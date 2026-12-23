import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/llm_provider_preset_controller.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/presentation/provider/catalog_error.dart';
import 'package:moodiary_assistant/src/presentation/provider/preset_error.dart';
import 'package:moodiary_assistant/src/presentation/widget/provider_logo.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';

class DesktopAssistantProviderPickerPage extends ConsumerStatefulWidget {
  const DesktopAssistantProviderPickerPage({super.key});
  @override
  ConsumerState<DesktopAssistantProviderPickerPage> createState() =>
      _DesktopProviderPickerState();
}

class _DesktopProviderPickerState
    extends ConsumerState<DesktopAssistantProviderPickerPage> {
  bool _refreshing = false;
  String _query = '';

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await ref.read(llmProviderPresetControllerProvider.notifier).refresh();
      if (!mounted) return;

      toast.success(message: context.l10n.assistant.llmPickerRefreshed);
    } catch (e) {
      if (mounted) {
        toast.error(message: assistantNetworkErrorText(e, context.l10n));
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _openCustom() async {
    final saved = await const AssistantProviderEditRoute().push<bool>(context);
    if (saved == true && mounted) Navigator.of(context).pop();
  }

  Future<void> _openPreset(LlmProviderPreset preset) async {
    final saved = await AssistantProviderEditRoute(presetId: preset.id)
        .push<bool>(context);
    if (saved == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final type = context.theme.typography;
    final catalog = ref.watch(llmProviderPresetControllerProvider);
    final query = _query.trim().toLowerCase();
    final presets = catalog.value
        ?.where((p) => p.name.toLowerCase().contains(query))
        .toList();
    final at = ref.read(llmPresetRepositoryProvider).cachedAt;
    return DesktopSettingsPage(
      title: context.l10n.assistant.llmPickerTitle,
      parents: [
        context.l10n.app.servicesAssistant,
        context.l10n.assistant.modelProviderTitle,
      ],
      action: MButton(
        variant: .tonal,
        icon: const Icon(LucideIcons.rotateCw, size: 16),
        label: context.l10n.assistant.llmPickerRefresh,
        busy: _refreshing,
        onPressed: _refresh,
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const .fromLTRB(8, 0, 8, 12),
            child: MField(
              autofocus: true,
              hintText: context.l10n.assistant.llmPickerSearchHint,
              leading: const Icon(LucideIcons.search, size: 16),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
        ),
        MSliverSettingGroup(
          showLeadingIcons: true,
          children: [
            MListTile(
              title: context.l10n.common.custom,
              subtitle: context.l10n.assistant.llmPickerCustomDes,
              leading: const Icon(LucideIcons.slidersHorizontal, size: 16),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: _openCustom,
            ),
          ],
        ),
        if (presets == null)
          SliverToBoxAdapter(
            child: catalog.hasError
                ? PresetError(onRetry: _refresh)
                : const Center(child: MSpinner()),
          )
        else ...[
          MSliverSettingGroup.builder(
            title: context.l10n.assistant.presetCatalog,
            trailing: Text(
              [
                context.l10n.assistant.llmPickerDataSource,
                if (at > 0)
                  context.l10n.assistant.llmPickerUpdatedAt(
                    time: formatEditorDateTime(
                      context,
                      .fromMillisecondsSinceEpoch(at),
                    ),
                  ),
              ].join(' · '),
              style: type.bodySmall.textMuted,
            ),
            dividerIndent: MListTile.leadingTextInsetOf(context),
            itemCount: presets.length,
            itemBuilder: (context, i) {
              final p = presets[i];
              return MListTile(
                title: p.name,
                leading: ProviderLogo(logoUrl: p.logoUrl, size: 18),
                secondaryTrailing: Text(
                  context.l10n.assistant.llmPickerModelCount(
                    count: p.models.length,
                  ),
                  style: type.bodySmall.textMuted,
                ),
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: () => _openPreset(p),
              );
            },
          ),
          if (presets.isEmpty)
            SliverToBoxAdapter(
              child: Center(
                child: Text(
                  context.l10n.assistant.llmPickerEmpty,
                  style: type.bodyMedium.textMuted,
                ),
              ),
            ),
        ],
      ],
    );
  }
}
