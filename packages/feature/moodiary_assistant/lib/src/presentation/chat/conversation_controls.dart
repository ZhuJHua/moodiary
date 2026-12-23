import 'dart:async';

import 'package:moodiary_assistant/src/application/conversation_controller.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/presentation/widget/provider_logo.dart';
import 'package:moodiary_assistant/src/presentation/widget/reasoning_label.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

const double _kModelChipMinHeight = 32;

class DisclaimerGate extends StatelessWidget {
  final VoidCallback onReview;

  const DisclaimerGate({super.key, required this.onReview});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const .all(32),
        child: Column(
          mainAxisSize: .min,
          children: [
            Icon(LucideIcons.shield, size: 56, color: scheme.textMuted),
            const SizedBox(height: 16),
            Text(
              l10n.assistant.disclaimerGateTitle,
              textAlign: .center,
              style: context.theme.typography.titleMedium.text,
            ),
            const SizedBox(height: 20),
            MButton(
              variant: .tonal,
              label: l10n.assistant.disclaimerGateAction,
              onPressed: onReview,
              icon: const Icon(LucideIcons.fileText),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModelChip extends StatelessWidget {
  final LlmProvider? provider;
  final bool providerMissing;
  final String modelLabel;
  final bool modelMissing;
  final bool catalogMissing;
  final String levelLabel;
  final VoidCallback? onTap;

  const _ModelChip({
    required this.provider,
    required this.providerMissing,
    required this.modelLabel,
    required this.modelMissing,
    required this.catalogMissing,
    required this.levelLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final provider = this.provider;
    final broken = modelLabel.isEmpty || modelMissing;

    final chip = MInkWell.fade(
      enabled: onTap != null,
      semanticButton: false,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _kModelChipMinHeight),
        child: Padding(
          padding: const .symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: .min,
            children: [
              if (providerMissing)
                Icon(
                  LucideIcons.triangleAlert,
                  size: 16,
                  color: scheme.danger.text,
                )
              else if (provider != null)
                ProviderLogo(
                  logoUrl: ProviderLogo.urlOf(provider.presetId),
                  size: 18,
                ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  modelLabel.isEmpty
                      ? l10n.assistant.historyModelUnset
                      : modelLabel,
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: broken
                      ? typography.labelSmall.dangerText
                      : typography.labelSmall.text,
                ),
              ),
              if (modelMissing) ...[
                const SizedBox(width: 6),
                if (context.theme.density.mode == .pointer)
                  MTooltip(
                    message: l10n.assistant.modelNotInCatalog,
                    child: Icon(
                      LucideIcons.triangleAlert,
                      size: 14,
                      color: scheme.danger.text,
                    ),
                  )
                else
                  Text(
                    l10n.assistant.modelNotInCatalog,
                    style: typography.labelSmall.dangerText,
                  ),
              ] else if (catalogMissing) ...[
                const SizedBox(width: 6),
                Icon(LucideIcons.cloudOff, size: 14, color: scheme.textMuted),
              ],
              if (levelLabel.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text('· $levelLabel', style: typography.labelSmall.textMuted),
              ],
              if (context.theme.density.mode == .pointer && onTap != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    LucideIcons.chevronDown,
                    size: 12,
                    color: scheme.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return Semantics(button: true, enabled: onTap != null, child: chip);
  }
}

class _StatusBanner extends StatelessWidget {
  final String text;
  final bool error;
  final VoidCallback? onTap;

  const _StatusBanner({
    required this.text,
    required this.error,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final typography = context.theme.typography.bodyMedium;
    return MSurface(
      color: error ? scheme.danger.subtle : scheme.selected,
      onTap: onTap,
      child: Padding(
        padding: const .all(12),
        child: Row(
          children: [
            Icon(
              LucideIcons.triangleAlert,
              color: error ? scheme.danger.onSubtle : scheme.onSelected,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: error
                    ? typography.onDangerSubtle
                    : typography.onSelected,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget? conversationStatus(
  Translations l10n,
  AssistantConversationController conversation, {
  required VoidCallback openSettings,
  required void Function(String) fillKey,
  required VoidCallback pickModel,
}) {
  if (!conversation.selection.resolved) return null;
  final provider = conversation.selection.provider;
  if (provider == null) {
    return _StatusBanner(
      text: l10n.assistant.notConfiguredBanner,
      error: true,
      onTap: openSettings,
    );
  }
  if (!conversation.selection.ready) {
    return _StatusBanner(
      text: l10n.assistant.providerKeyMissingBanner(name: provider.name),
      error: true,
      onTap: () => fillKey(provider.id),
    );
  }
  if (conversation.selection.providerMissing) {
    return _StatusBanner(
      text: l10n.assistant.providerMissingBanner(name: provider.name),
      error: false,
      onTap: conversation.sending ? null : pickModel,
    );
  }
  return null;
}

Widget conversationModelChip(
  Translations l10n,
  AssistantConversationController conversation,
  VoidCallback pickModel,
) {
  return _ModelChip(
    provider: conversation.selection.provider,
    providerMissing: conversation.selection.providerMissing,
    modelLabel:
        conversation.selection.activeModel?.name ??
        conversation.selection.modelId,
    modelMissing: conversation.selection.modelMissing,
    catalogMissing: conversation.selection.catalogMissing,
    levelLabel: conversation.selection.reasoningLevels.isEmpty
        ? ''
        : conversation.selection.effectiveLevel.isEmpty
        ? l10n.assistant.reasoningOff
        : reasoningLevelLabel(conversation.selection.effectiveLevel, l10n),
    onTap: conversation.sending ? null : pickModel,
  );
}

Future<bool> confirmModelSwitch(
  BuildContext context,
  ModelSwitchImpact impact,
) async {
  final l10n = context.l10n;
  final notes = <String>[];

  if (impact.images > 0) {
    notes.add(l10n.assistant.modelSwitchNoImages(count: impact.images));
  }
  if (impact.dropPending) notes.add(l10n.assistant.modelSwitchDropPending);
  if (impact.smallerContext) {
    notes.add(l10n.assistant.modelSwitchSmallerContext);
  }
  if (notes.isEmpty) return true;
  return MAlert.confirm(
    context,
    icon: LucideIcons.cpu,
    title: l10n.assistant.modelSwitchTitle,
    message: notes.join('\n'),
    confirmLabel: l10n.assistant.modelSwitchConfirm,
  );
}

Future<bool> reviewDisclaimer(BuildContext context) async {
  final l10n = context.l10n;
  final agreed = await MAlert.confirm(
    context,
    icon: LucideIcons.shieldAlert,
    title: l10n.assistant.disclaimerTitle,
    message: l10n.assistant.disclaimerContent,
    confirmLabel: l10n.assistant.disclaimerAgree,
    cancelLabel: l10n.assistant.disclaimerDecline,
    barrierDismissible: false,
  );

  if (agreed) MoodiaryKVs.assistantDisclaimerAccepted.set(true);
  return agreed;
}
