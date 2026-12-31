import 'dart:async';

import 'package:fast_llama/fast_llama.dart' show HardwareInfo;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import '../models/local_models.dart';
import '../models/model_store.dart';
import '../search/semantic_providers.dart';
import 'model_status_labels.dart';

class DesktopLocalModelsPage extends ConsumerWidget {
  const DesktopLocalModelsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final models = ref.watch(localModelsProvider);
    final hardwareAsync = ref.watch(localHardwareProvider);
    final hardware = hardwareAsync.value;
    final source = ref.watch(kvValueProvider(MoodiaryKVs.modelSource));
    final type = context.theme.typography;
    final selected = ref.watch(kvValueProvider(MoodiaryKVs.localChatModel));
    if (models == null) {
      return DesktopSettingsPage(
        title: context.l10n.assistant.localModels,
        parents: [
          context.l10n.app.servicesAssistant,
          context.l10n.assistant.modelProviderTitle,
        ],
        child: Center(
          child: hardwareAsync.isLoading
              ? const MSpinner()
              : Text(
                  context.theme.platform == TargetPlatform.windows
                      ? context.l10n.assistant.localHardwareUnsupportedWindows
                      : context.l10n.assistant.localHardwareUnsupported,
                  style: type.bodyMedium.textMuted,
                ),
        ),
      );
    }
    int gb(int bytes) => (bytes / (1 << 30)).round();
    final hardwareLabel = hardware == null
        ? null
        : hardware.unified
        ? context.l10n.assistant.localMemory(gb: gb(hardware.ramBytes))
        : context.l10n.assistant.localMemoryDiscrete(
            vram: gb(hardware.vramBytes),
            ram: gb(hardware.ramBytes),
          );
    return DesktopSettingsPage(
      title: context.l10n.assistant.localModels,
      parents: [
        context.l10n.app.servicesAssistant,
        context.l10n.assistant.modelProviderTitle,
      ],
      action: _ImportModelButton(models),
      slivers: [
        SliverToBoxAdapter(
          child: ListenableBuilder(
            listenable: Listenable.merge([
              for (final r in ModelRole.chats) models.status(r),
            ]),
            builder: (context, _) {
              final available = ModelRole.available(hardware);
              final installed = available
                  .where((r) => models.status(r).value.phase == .installed)
                  .toList();
              final current =
                  installed.where((r) => r.model == selected).firstOrNull ??
                  installed.firstOrNull;
              return MListGroup(
                children: [
                  MListHeader(
                    first: true,
                    title: context.l10n.assistant.localChat,
                    trailing: hardwareLabel == null
                        ? null
                        : Text(hardwareLabel, style: type.bodySmall.textMuted),
                  ),
                  for (final r in available)
                    DesktopChatModelRow(
                      models,
                      r,
                      selected: r == current,
                      recommended: r == ModelRole.recommendedFor(hardware),
                    ),
                  // Files brought over from a larger machine can only be deleted.
                  for (final r in ModelRole.chats)
                    if (!available.contains(r) &&
                        models.status(r).value.phase != .absent)
                      DesktopChatModelRow(
                        models,
                        r,
                        removeOnlyReason: _requiredLabel(
                          context.l10n,
                          r,
                          hardware,
                        ),
                      ),
                ],
              );
            },
          ),
        ),
        SliverToBoxAdapter(
          child: MListGroup(
            children: [
              MListHeader(title: context.l10n.assistant.localSearch),
              ValueListenableBuilder(
                valueListenable: models.status(.retrieval),
                builder: (context, status, _) => _RetrievalRow(models, status),
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: ListenableBuilder(
            listenable: Listenable.merge([
              for (final r in ModelRole.values) models.status(r),
            ]),
            builder: (context, _) {
              final busy = ModelRole.values.any(
                (r) => models.status(r).value.phase.busy,
              );
              return MListGroup(
                children: [
                  MListHeader(title: context.l10n.assistant.localOther),
                  MListTile.select<ModelSource>(
                    title: context.l10n.assistant.localSource,
                    subtitle: busy
                        ? context.l10n.assistant.localSourceLocked
                        : null,
                    value: ModelSource.of(source),
                    options: [
                      for (final s in ModelSource.values)
                        MSelectOption(value: s, label: s.label),
                    ],
                    onChanged: busy
                        ? null
                        : (s) => MoodiaryKVs.modelSource.set(s.name),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ImportModelButton extends ConsumerWidget {
  const _ImportModelButton(this.models);
  final ModelStore models;

  Future<void> _import(WidgetRef ref) async {
    final picked = await ref
        .read(filePickerProvider)
        .pickFiles(allowedExtensions: const ['gguf']);
    if (picked.isEmpty) return;
    final result = await models.importFiles([
      for (final file in picked) file.path,
    ]);
    if (result.failed > 0) {
      toast.error(message: l10n.diary.modelFileError);
    } else if (result.imported > 0) {
      toast.success(
        message: l10n.assistant.localImportDone(count: result.imported),
      );
    } else if (result.existing > 0) {
      toast.info(message: l10n.assistant.localImportExisting);
    } else if (!result.cancelled) {
      toast.error(message: l10n.assistant.localImportNoMatch);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ValueListenableBuilder(
    valueListenable: models.importing,
    builder: (context, importing, _) {
      if (!importing) {
        return MButton(
          label: context.l10n.assistant.localImport,
          variant: .neutral,
          icon: const Icon(LucideIcons.fileInput, size: 16),
          onPressed: () => unawaited(_import(ref)),
        );
      }
      return Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          const MSpinner(size: MSpinner.xs),
          MButton(
            label: context.l10n.common.cancel,
            variant: .neutral,
            icon: const Icon(LucideIcons.x, size: 16),
            onPressed: () => unawaited(models.cancelImports()),
          ),
        ],
      );
    },
  );
}

class _RetrievalRow extends ConsumerWidget {
  const _RetrievalRow(this.models, this.status);
  final ModelStore models;
  final ModelStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const role = ModelRole.retrieval;
    final indexing = ref.watch(indexingPercentProvider);
    final total = models.size(role);
    final phase = status.phase;
    final remove = _DeleteButton(models, role);
    return MListTile(
      title: role.model,
      subtitleWidget: _StatusSubtitle(
        indexing != null
            ? context.l10n.diary.indexing(percent: indexing)
            : phase == .absent || phase == .installed
            ? '${modelSize(total)} · ${context.l10n.assistant.localSearchPurpose}'
            : status.label(context.l10n, total),
        phase: phase,
        progress: indexing != null ? indexing / 100 : status.fraction(total),
      ),
      secondaryTrailing: phase.failed || phase == .paused ? remove : null,
      trailing: switch (phase) {
        .installed => remove,
        .verifying => null,
        _ => _TransferButton(models, role, status),
      },
    );
  }
}

class _TransferButton extends StatelessWidget {
  const _TransferButton(
    this.models,
    this.role,
    this.status, {
    this.variant = .tonal,
    this.onInstalled,
  });
  final ModelStore models;
  final ModelRole role;
  final ModelStatus status;
  final MButtonVariant variant;
  final VoidCallback? onInstalled;

  @override
  Widget build(BuildContext context) => switch (status.phase) {
    .deleting => const MSpinner(size: MSpinner.xs),
    final phase => MButton(
      label: status.actionLabel(context.l10n),
      variant: variant,
      size: .sm,
      onPressed: () async {
        if (phase.busy) return models.pause(role);
        await models.download(role);
        if (models.status(role).value.phase == .installed) onInstalled?.call();
      },
    ),
  };
}

class _StatusSubtitle extends StatelessWidget {
  const _StatusSubtitle(this.text, {required this.phase, this.progress});
  final String text;
  final ModelPhase phase;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final style = context.theme.typography.bodySmall;
    return Column(
      crossAxisAlignment: .start,
      mainAxisSize: .min,
      spacing: 6,
      children: [
        Text(text, style: phase.failed ? style.dangerText : style.textMuted),
        if (phase.busy || progress != null) MProgressBar(value: progress),
      ],
    );
  }
}

class _DeleteButton extends StatelessWidget {
  const _DeleteButton(this.models, this.role);
  final ModelStore models;
  final ModelRole role;

  @override
  Widget build(BuildContext context) {
    final label = context.l10n.assistant.localDelete(name: role.model);
    return MIconButton(
      tooltip: label,
      icon: const Icon(LucideIcons.trash2, size: 16),
      onPressed: () async {
        final confirmed = await MAlert.confirm(
          context,
          title: label,
          message: context.l10n.assistant.localDeleteHint,
          confirmLabel: context.l10n.common.delete,
          isDestructive: true,
        );
        if (confirmed && context.mounted) await models.delete(role);
      },
    );
  }
}

String _requiredLabel(
  Translations l10n,
  ModelRole role,
  HardwareInfo? hardware,
) {
  if (hardware?.unified != false) {
    return l10n.assistant.localRequired(gb: role.minimumGB);
  }
  if (role.minTotalGB > 0) {
    return l10n.assistant.localRequiredDiscreteTotal(
      vram: role.minVramGB,
      ram: role.minRamGB,
      total: role.minTotalGB,
    );
  }
  return l10n.assistant.localRequiredDiscrete(
    vram: role.minVramGB,
    ram: role.minRamGB,
  );
}

class DesktopChatModelRow extends StatelessWidget {
  const DesktopChatModelRow(
    this.models,
    this.role, {
    super.key,
    this.selected = false,
    this.recommended = false,
    this.start = false,
    this.removeOnlyReason,
  });
  final ModelStore models;
  final ModelRole role;
  final bool selected, recommended, start;
  final String? removeOnlyReason;

  void _select() {
    MoodiaryKVs.localChatModel.set(role.model);
    setAssistantDefault(localProviderId);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: models.status(role),
    builder: (context, status, _) {
      final total = models.size(role);
      final phase = status.phase;
      final l10n = context.l10n;
      final removeOnly = removeOnlyReason != null;
      final contextLabel = l10n.assistant.localContext(
        k: models.contextTokens(role) ~/ 1024,
      );
      final subtitle = phase == .absent || phase == .installed
          ? start
                ? '${role.model} · ${modelSize(total)} · $contextLabel'
                : removeOnly
                ? '${modelSize(total)} · $removeOnlyReason'
                : '${modelSize(total)} · $contextLabel'
          : status.label(context.l10n, total);
      final delete = _DeleteButton(models, role);
      return MListTile(
        title: start ? l10n.assistant.localStart : role.model,
        titleWidget: recommended
            ? Row(
                spacing: 8,
                children: [
                  Flexible(child: Text(role.model)),
                  MTag(label: l10n.assistant.localRecommended),
                ],
              )
            : null,
        subtitleWidget: _StatusSubtitle(
          subtitle,
          phase: phase,
          progress: status.fraction(total),
        ),
        trailing: removeOnly
            ? (phase == .deleting ? const MSpinner(size: MSpinner.xs) : delete)
            : switch (phase) {
                .installed =>
                  selected
                      ? MTag(
                          label: l10n.assistant.modelProviderDefault,
                          tone: .selected,
                        )
                      : MButton(
                          label: l10n.assistant.makeDefault,
                          variant: .plain,
                          size: .sm,
                          onPressed: _select,
                        ),
                .verifying => null,
                _ => _TransferButton(
                  models,
                  role,
                  status,
                  variant: start ? .filled : .tonal,
                  onInstalled: start ? _select : null,
                ),
              },
        secondaryTrailing:
            !start &&
                !removeOnly &&
                (phase == .installed || phase.failed || phase == .paused)
            ? delete
            : null,
      );
    },
  );
}
