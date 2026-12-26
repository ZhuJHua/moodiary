import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/context_window_usage.dart';
import 'package:moodiary_assistant/src/presentation/model/model_picker_widgets.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

class MobileModelTile extends StatelessWidget {
  final ModelOption option;
  final CustomLlmModel? custom;
  final bool selected;
  final bool missing;
  final VoidCallback? onTap;
  final Widget? below;

  const MobileModelTile({
    super.key,
    required this.option,
    this.custom,
    required this.selected,
    required this.missing,
    required this.onTap,
    required this.below,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final l10n = context.l10n;
    final secondary = selected ? scheme.onAccentSoft : scheme.textMuted;
    final preset = option.preset;
    final badges = <Widget>[
      if (preset != null) ...[
        if (preset.toolCall)
          MTag(icon: LucideIcons.wrench, label: l10n.assistant.tool),
        if (preset.reasoning)
          MTag(
            icon: LucideIcons.brain,
            label: l10n.assistant.modelProviderBadgeReasoning,
          ),
        if (preset.acceptsImage)
          MTag(
            icon: LucideIcons.image,
            label: l10n.assistant.modelProviderBadgeVision,
          ),
        if (formatOptionalContextTokens(preset.contextLimit) case final ctx?)
          MTag(icon: LucideIcons.chevronsUpDown, label: ctx),
        if (formatPrice(preset.inputCost, preset.outputCost) case final price?)
          MTag(icon: LucideIcons.banknote, label: price),
      ] else if (custom case final c?) ...[
        if (c.toolCall)
          MTag(icon: LucideIcons.wrench, label: l10n.assistant.tool),
        if (c.reasoning)
          MTag(
            icon: LucideIcons.brain,
            label: l10n.assistant.modelProviderBadgeReasoning,
          ),
        if (c.attachment)
          MTag(
            icon: LucideIcons.image,
            label: l10n.assistant.modelProviderBadgeVision,
          ),
        if (formatOptionalContextTokens(c.contextLimit) case final ctx?)
          MTag(icon: LucideIcons.chevronsUpDown, label: ctx),
      ],
    ];

    return Opacity(
      opacity: onTap == null ? context.theme.states.disabledOpacity : 1,
      child: MListTile(
        onTap: onTap,
        selected: selected,
        trailing: selected
            ? const Icon(LucideIcons.circleCheck, size: 18)
            : null,
        titleWidget: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    option.label,
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: selected
                        ? typography.titleSmall.emphasized.onAccentSoft
                        : typography.titleSmall.text,
                  ),
                ),
                if (missing) ...[
                  const SizedBox(width: 6),
                  MTag(label: l10n.assistant.modelNotInCatalog, tone: .danger),
                ] else if (option.deprecated) ...[
                  const SizedBox(width: 6),
                  Text(
                    l10n.assistant.modelDeprecated,
                    style: typography.labelSmall.withColor(secondary),
                  ),
                ],
              ],
            ),
            if (option.label != option.id)
              Text(
                option.id,
                maxLines: 1,
                overflow: .ellipsis,
                style: typography.labelSmall.withColor(secondary),
              ),
            if (badges.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: badges),
            ],
            ?below,
          ],
        ),
      ),
    );
  }
}
