import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/context_window_usage.dart';
import 'package:moodiary_assistant/src/application/model_picker_controller.dart';
import 'package:moodiary_assistant/src/presentation/model/model_picker_widgets.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

Future<String?> showDesktopModelPicker(
  BuildContext context, {
  required String providerName,
  required List<ModelOption> options,
  required String modelId,
}) {
  return MSheet.show<String>(
    context,
    width: 520,
    builder: (sheetContext) => _ModelPickerBody(
      providerName: providerName,
      options: options,
      modelId: modelId,
    ),
  );
}

class _ModelPickerBody extends StatefulWidget {
  final String providerName;
  final List<ModelOption> options;
  final String modelId;

  const _ModelPickerBody({
    required this.providerName,
    required this.options,
    required this.modelId,
  });

  @override
  State<_ModelPickerBody> createState() => _ModelPickerBodyState();
}

class _ModelPickerBodyState extends State<_ModelPickerBody> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typography = context.theme.typography;
    final visible = filterModels(widget.options, _query);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .62,
      ),
      child: MSheetScaffold<String>(
        title: l10n.assistant.modelProviderPickModel,
        showCloseButton: true,
        subtitle: [
          widget.providerName,
          l10n.assistant.availableModelsCount(
            count: widget.options.where((o) => !o.deprecated).length,
          ),
        ].join(' · '),
        icon: LucideIcons.cpu,
        actions: [MAction(label: l10n.common.cancel, role: .cancel)],
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const .only(bottom: 8),
              child: MField(
                controller: _search,
                autofocus: true,
                leading: const Icon(LucideIcons.search, size: 16),
                hintText: l10n.assistant.modelProviderSearchModelHint,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          ),
          if (visible.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const .symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    l10n.assistant.modelProviderNoModelMatch,
                    style: typography.bodySmall.textMuted,
                  ),
                ),
              ),
            )
          else
            MSliverSettingGroup(
              color: context.theme.colors.fill,
              children: [
                for (final option in visible)
                  _DesktopModelTile(
                    option: option,
                    selected: option.id == widget.modelId,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DesktopModelTile extends StatelessWidget {
  const _DesktopModelTile({required this.option, required this.selected});
  final ModelOption option;
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.theme.typography;
    final preset = option.preset;
    final details = [
      if (preset != null) ...[
        if (preset.toolCall) l10n.assistant.tool,
        if (preset.reasoning) l10n.assistant.modelProviderBadgeReasoning,
        if (preset.acceptsImage) l10n.assistant.modelProviderBadgeVision,
        ?formatOptionalContextTokens(preset.contextLimit),
        ?formatPrice(preset.inputCost, preset.outputCost),
      ],
    ].join(' · ');
    return Opacity(
      opacity: option.deprecated ? context.theme.states.disabledOpacity : 1,
      child: MListTile(
        titleWidget: Row(
          spacing: 8,
          children: [
            Flexible(
              child: Text(
                option.label,
                style: type.bodyMedium.text,
                overflow: .ellipsis,
              ),
            ),
            if (option.id != option.label)
              Flexible(
                child: Text(
                  option.id,
                  style: type.bodySmall.textMuted,
                  overflow: .ellipsis,
                ),
              ),
          ],
        ),
        subtitle: details.isEmpty ? null : details,
        trailing: option.deprecated
            ? Text(
                l10n.assistant.modelDeprecated,
                style: type.bodySmall.textMuted,
              )
            : selected
            ? const Icon(LucideIcons.check, size: 16)
            : null,
        onTap: option.deprecated
            ? null
            : () => Navigator.of(context).pop(option.id),
      ),
    );
  }
}
