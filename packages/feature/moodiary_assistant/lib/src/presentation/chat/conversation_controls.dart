import 'dart:async';

import 'package:moodiary_assistant/src/application/attached_file.dart';
import 'package:moodiary_assistant/src/application/conversation_controller.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/presentation/widget/provider_logo.dart';
import 'package:moodiary_assistant/src/presentation/widget/reasoning_label.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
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

    final chip = MInkWell(
      enabled: onTap != null,
      semanticButton: false,
      onTap: onTap,
      borderRadius: BorderRadius.circular(
        MuiRadius.forHeight(_kModelChipMinHeight),
      ),
      backgroundColor: MColors.transparent,
      hoverColor: scheme.fill,
      pressedColor: scheme.fillHover,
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
                ProviderLogo.of(provider, size: 18),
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
                MTooltip(
                  message: l10n.assistant.modelNotInCatalog,
                  child: Icon(
                    LucideIcons.triangleAlert,
                    size: 14,
                    color: scheme.danger.text,
                  ),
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
  if (conversation.pinnedNotice case final notice?) {
    return _StatusBanner(
      text: notice,
      error: true,
      onTap: conversation.backendUnavailable ? null : pickModel,
    );
  }
  if (provider == null) {
    return _StatusBanner(
      text: l10n.assistant.notConfiguredBanner,
      error: true,
      onTap: conversation.selection.providers.isNotEmpty
          ? pickModel
          : openSettings,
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
      onTap: conversation.sending || conversation.backendUnavailable
          ? null
          : pickModel,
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
    modelLabel: conversation.selection.modelLabel,
    modelMissing: conversation.selection.modelMissing,
    catalogMissing: conversation.selection.catalogMissing,
    levelLabel: conversation.selection.reasoningLevels.isEmpty
        ? ''
        : conversation.selection.effectiveLevel.isEmpty
        ? l10n.assistant.reasoningOff
        : reasoningLevelLabel(conversation.selection.effectiveLevel, l10n),
    onTap: conversation.sending || conversation.backendUnavailable
        ? null
        : pickModel,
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

Future<bool> reviewDisclaimer(
  BuildContext context, {
  bool offline = false,
}) async {
  final l10n = context.l10n;
  final message = offline
      ? l10n.assistant.disclaimerLocalContent
      : l10n.assistant.disclaimerContent;
  final agreed = await MAlert.confirm(
    context,
    icon: LucideIcons.shieldAlert,
    title: l10n.assistant.disclaimerTitle,
    message: message,
    confirmLabel: l10n.assistant.disclaimerAgree,
    cancelLabel: l10n.assistant.disclaimerDecline,
    barrierDismissible: false,
  );

  if (agreed) {
    final key = offline
        ? MoodiaryKVs.assistantLocalDisclaimerAccepted
        : MoodiaryKVs.assistantDisclaimerAccepted;
    key.set(true);
  }
  return agreed;
}

enum AssistantContextAction { file, image }

Future<void> showAddContextMenu(
  BuildContext anchorContext, {
  required Translations l10n,
  required VoidCallback onPickFile,
  VoidCallback? onPickImage,
}) async {
  final a = l10n.assistant;
  final selected = await MMenu.show<AssistantContextAction>(
    anchorContext,
    entries: [
      MMenuHeader(a.addContextTitle),
      MMenuEntry(
        value: .file,
        label: a.addContextFile,
        icon: LucideIcons.paperclip,
      ),
      if (onPickImage != null)
        MMenuEntry(
          value: .image,
          label: a.addContextImage,
          icon: LucideIcons.image,
        ),
    ],
  );
  switch (selected) {
    case null:
      return;
    case .file:
      onPickFile();
    case .image:
      onPickImage?.call();
  }
}

Future<void> compactConversationWithFeedback(
  AssistantConversationController conversation,
  Translations l10n, {
  required bool Function() isMounted,
}) async {
  final a = l10n.assistant;
  final result = await conversation.compact();
  if (!isMounted()) return;
  switch (result) {
    case null:
      return;
    case .nothing:
      toast.info(message: a.compactNothing);
    case .failed:
      toast.error(message: a.compactFailed);
    case .compacted:
      toast.success(message: a.compactedNow);
  }
}

Future<bool> attachPickedAssistantFiles({
  required Iterable<XFile> files,
  required AssistantConversationController conversation,
  required IHeifDecoder? heifDecoder,
  required Translations l10n,
  required bool Function() isMounted,
}) async {
  final generation = conversation.generation;
  final allowImages = conversation.selection.canSendImage;
  XFile? imageFile;
  final textCandidates = <XFile>[];
  TextFileReadFailure? failure;

  for (final file in files) {
    final nameOrPath = file.name.isNotEmpty ? file.name : file.path;
    if (allowImages && FileExtensions.isImage(nameOrPath)) {
      imageFile ??= file;
    } else if (FileExtensions.isTextDocument(nameOrPath)) {
      textCandidates.add(file);
    } else {
      failure ??= .unsupportedText;
    }
  }

  var attached = false;
  if (imageFile != null) {
    final saved = await MediaManager.saveImage(imageFile, decoder: heifDecoder);
    if (!isMounted() ||
        conversation.sending ||
        generation != conversation.generation) {
      return false;
    }
    if (saved == null) {
      toast.error(message: l10n.editor.toolbar.insertFailed);
    } else {
      conversation.setPendingImage(saved);
      attached = true;
    }
  }

  var dropped = 0;
  if (textCandidates.isNotEmpty) {
    final result = await readAttachedTextFiles(textCandidates);
    if (!isMounted() ||
        conversation.sending ||
        generation != conversation.generation) {
      return attached;
    }
    if (result.files.isNotEmpty) {
      dropped = conversation.addPendingFiles(result.files);
      if (dropped < result.files.length) attached = true;
    }
    failure ??= result.failure;
  }

  if (!isMounted()) return attached;
  if (failure != null) {
    toast.error(
      message: switch (failure) {
        .tooLarge => l10n.assistant.fileTooLarge,
        .unsupportedText => l10n.assistant.fileUnsupportedText,
      },
    );
  } else if (dropped > 0) {
    toast.info(
      message: l10n.assistant.fileLimitReached(max: kMaxPendingAttachedFiles),
    );
  }
  return attached;
}
