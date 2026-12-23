import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/embedding_model_actions.dart';
import 'package:moodiary_assistant/src/presentation/services/embedding_widgets.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_ml/moodiary_ml.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../../application/embedding_transfer.dart';

class DesktopServicesPage extends ConsumerWidget {
  const DesktopServicesPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transferring = ref.watch(
      embeddingTransferProvider.select((p) => p != null),
    );
    final source = MapTileSource.of(
      ref.watch(kvValueProvider(MoodiaryKVs.mapTileSource)),
    );
    final host = ref.watch(kvValueOrProvider(MoodiaryKVs.qweatherApiHost, ''));
    final endpoint = ref
        .watch(kvValueProvider(MoodiaryKVs.modelDownloadEndpoint))
        .trim();
    final downloadHost =
        Uri.tryParse(HfHub.normalize(endpoint))?.authority ?? endpoint;
    return DesktopSettingsPage(
      title: context.l10n.app.services,
      slivers: [
        const _DesktopSemanticSection(),
        MSliverSettingGroup(
          title: context.l10n.app.servicesModelDownload,
          children: [
            MListSubgroup(
              parent: MListTile.select<bool>(
                title: context.l10n.app.servicesHfEndpoint,
                subtitle: endpoint.isEmpty ? downloadHost : null,
                value: endpoint.isNotEmpty,
                options: [
                  MSelectOption(
                    value: false,
                    label: context.l10n.app.servicesHfOfficial,
                  ),
                  MSelectOption(value: true, label: context.l10n.common.custom),
                ],
                onChanged: transferring
                    ? null
                    : (custom) => applyEndpoint(context, endpoint, custom),
              ),
              children: [
                if (endpoint.isNotEmpty)
                  MListTile(
                    title: context.l10n.app.servicesHfCustomAddress,
                    secondaryTrailing: _ServiceValue(downloadHost),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: transferring
                        ? null
                        : () => applyEndpoint(context, endpoint, true),
                  ),
              ],
            ),
          ],
        ),
        MSliverSettingGroup(
          title: context.l10n.app.servicesQweather,
          children: [
            _DesktopSecretTile(
              kv: .qweatherKey,
              title: context.l10n.assistant.modelProviderApiKey,
            ),
            MListTile(
              title: context.l10n.app.servicesApiHost,
              secondaryTrailing: _ServiceValue(host),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () async {
                final value = await MAlert.prompt(
                  context,
                  title: context.l10n.app.servicesApiHost,
                  initialValue: host,
                  hintText: context.l10n.app.servicesQweatherHostHint,
                  confirmLabel: context.l10n.common.save,
                  showCloseButton: true,
                );
                if (value == null) return;
                MoodiaryKVs.qweatherApiHost.set(value);
                toast.success(message: l10n.app.servicesSaved);
              },
            ),
          ],
        ),
        MSliverSettingGroup(
          title: context.l10n.app.servicesMap,
          children: [
            MListSubgroup(
              parent: MListTile.select<MapTileSource>(
                title: context.l10n.diary.mapSource,
                value: source,
                placeholder: context.l10n.common.notConfigured,
                options: [
                  for (final item in MapTileSource.values)
                    MSelectOption(value: item, label: item.label(context)),
                ],
                onChanged: (next) => MoodiaryKVs.mapTileSource.set(next.name),
              ),
              children: [
                if (source == .tianditu)
                  _DesktopSecretTile(
                    kv: .tiandituKey,
                    title: context.l10n.diary.mapTiandituKey,
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _ServiceValue extends StatelessWidget {
  const _ServiceValue(this.value);
  final String value;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 260),
    child: Text(
      value.isEmpty ? context.l10n.common.notConfigured : value,
      style: context.theme.typography.bodyMedium.textMuted,
      maxLines: 1,
      overflow: .ellipsis,
    ),
  );
}

class _DesktopSecretTile extends ConsumerWidget {
  const _DesktopSecretTile({required this.kv, required this.title});
  final MoodiarySecureKVs kv;
  final String title;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final secret = ref.watch(secretKvProvider(kv));
    final value = secret.value ?? '';
    final weather = kv == .qweatherKey;
    return MListTile(
      title: title,
      secondaryTrailing: secret.isLoading
          ? const MSpinner()
          : _ServiceValue(
              secret.hasError
                  ? context.l10n.common.loadFailed
                  : value.isEmpty
                  ? ''
                  : context.l10n.common.configured,
            ),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: secret.isLoading
          ? null
          : () async {
              final result = await MAlert.prompt(
                context,
                title: weather
                    ? context.l10n.app.servicesQweatherKeyTitle
                    : title,
                icon: LucideIcons.key,
                message: weather
                    ? context.l10n.app.servicesQweatherKeyHint
                    : null,
                label: title,
                initialValue: value,
                obscureText: true,
                showClear: true,
                showCloseButton: true,
                confirmLabel: context.l10n.common.save,
              );
              if (result == null || !context.mounted) return;
              try {
                if (result.isEmpty) {
                  await kv.remove();
                } else {
                  await kv.set(result);
                }
                if (!context.mounted) return;
                ref.invalidate(secretKvProvider(kv));
                toast.success(message: context.l10n.app.servicesSaved);
              } catch (e, s) {
                logger.e('保存 $kv 失败', error: e, stackTrace: s);
                toast.error(message: context.l10n.app.servicesSaveFailed);
              }
            },
    );
  }
}

class _DesktopSemanticSection extends ConsumerStatefulWidget {
  const _DesktopSemanticSection();
  @override
  ConsumerState<_DesktopSemanticSection> createState() =>
      _DesktopSemanticState();
}

class _DesktopSemanticState extends ConsumerState<_DesktopSemanticSection> {
  late final _manager = ref.read(embeddingModelManagerProvider);

  bool _rebuilding = false;

  Future<void> _rebuild() async {
    setState(() => _rebuilding = true);
    try {
      final count = await EmbeddingModelActions(
        _manager,
        ref.read(embedIndexServiceProvider),
      ).rebuild();
      if (count != null) {
        toast.success(message: l10n.app.semanticRebuildDone(count: count));
      }
    } finally {
      if (mounted) setState(() => _rebuilding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(kvValueProvider(MoodiaryKVs.embeddingModelId));
    final active = _manager.active;
    final progress = ref.watch(embeddingTransferProvider);
    return MSliverSettingGroup(
      title: context.l10n.app.semanticTitle,
      first: true,
      children: [
        MListSubgroup(
          parent: MListTile(
            title: context.l10n.app.semanticModelTitle,
            secondaryTrailing: _ServiceValue(
              progress == null
                  ? active?.displayName ?? context.l10n.app.semanticStateOff
                  : progress.cancel == null
                  ? context.l10n.app.semanticVerifying
                  : context.l10n.app.semanticDownloading(
                      percent: progress.percent,
                    ),
            ),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: _openPicker,
          ),
          children: [
            if (active != null)
              MListTile(
                title: context.l10n.app.semanticRebuildTitle,
                subtitle: context.l10n.app.semanticRebuildSubtitle,
                trailing: MButton(
                  label: context.l10n.app.semanticRebuildAction,
                  variant: .neutral,
                  busy: _rebuilding,
                  onPressed: progress == null ? _rebuild : null,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _openPicker() => MSheet.show<void>(
    context,
    width: 520,
    builder: (_) => _DesktopEmbeddingPicker(manager: _manager),
  );
}

class _DesktopEmbeddingPicker extends ConsumerStatefulWidget {
  final EmbeddingModelManager manager;
  const _DesktopEmbeddingPicker({required this.manager});
  @override
  ConsumerState<_DesktopEmbeddingPicker> createState() =>
      _DesktopEmbeddingPickerState();
}

class _DesktopEmbeddingPickerState
    extends ConsumerState<_DesktopEmbeddingPicker> {
  DownloadProgress? get _progress => ref.read(embeddingTransferProvider);
  EmbeddingModelManager get _manager => widget.manager;

  EmbeddingModelActions get _actions =>
      EmbeddingModelActions(_manager, ref.read(embedIndexServiceProvider));
  Future<void> _activate(EmbeddingModelSpec spec) async {
    final downloaded = _manager.isDownloaded(spec);
    final sizeMb = (spec.sizeBytes / (1024 * 1024)).round();
    final confirmed = await MAlert.confirm(
      context,
      title: l10n.app.semanticEnableTitle,
      message: downloaded
          ? l10n.app.semanticActivateLocalMessage
          : l10n.app.semanticActivateDownloadMessage(size: '$sizeMb MB'),
      confirmLabel: l10n.app.semanticEnableConfirm,
    );
    if (!confirmed || !mounted) return;
    if (_progress != null) return;
    final transfer = ref.read(embeddingTransferProvider.notifier);
    if (!downloaded) {
      transfer.update((spec: spec, cancel: null, received: 0, total: 0));
    }
    final result = await _actions.activate(
      spec,
      downloaded: downloaded,
      publish: transfer.update,
    );

    switch (result) {
      case .cancelled:
        return;
      case .failed:
        toast.error(message: l10n.app.semanticEnableFailed);
      case .downloadFailed:
        toast.error(message: l10n.app.servicesModelDownloadFailed);
      case .enabled:
        toast.success(message: l10n.app.semanticEnabled);
        if (mounted && ModalRoute.isCurrentOf(context) == true) {
          Navigator.of(context).pop();
        }
    }
  }

  Future<void> _delete(EmbeddingModelSpec spec) async {
    final confirmed = await MAlert.confirm(
      context,
      title: l10n.app.semanticDeleteTitle,
      message: l10n.app.semanticDeleteMessage,
      confirmLabel: l10n.app.semanticDeleteConfirm,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    await _manager.delete(spec);
    if (mounted) setState(() {});
  }

  Future<void> _disable() async {
    final confirmed = await MAlert.confirm(
      context,
      title: l10n.app.semanticDisableTitle,
      message: l10n.app.semanticDisableMessage,
      confirmLabel: l10n.app.semanticDisableConfirm,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    if (await _actions.disable() && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final type = context.theme.typography;
    final progress = ref.watch(embeddingTransferProvider);
    ref.watch(kvValueProvider(MoodiaryKVs.embeddingModelId));
    final active = _manager.active;
    return MSheetScaffold<void>(
      title: context.l10n.app.semanticPickTitle,
      subtitle: context.l10n.app.semanticModelPrivacy,
      showCloseButton: true,
      icon: LucideIcons.cpu,
      actions: [MAction(label: context.l10n.common.close, role: .cancel)],
      leadingAction: progress == null
          ? null
          : Text(
              context.l10n.app.semanticBackgroundDownload,
              style: type.bodySmall.textMuted,
            ),
      child: MListGroup(
        showLeadingIcons: true,
        children: [
          for (final spec in embeddingModelCatalog)
            if (progress != null && progress.spec.id == spec.id)
              _download(context, progress)
            else
              EmbeddingModelTile(
                spec: spec,
                manager: _manager,
                progress: _progress,
                isActive: spec.id == active?.id,
                onDelete: () => _delete(spec),
                onActivate: () => _activate(spec),
              ),
          if (active != null || progress != null)
            Opacity(
              opacity: progress == null
                  ? 1
                  : context.theme.states.disabledOpacity,
              child: MListTile(
                leading: Icon(
                  LucideIcons.circleOff,
                  color: context.theme.colors.danger.text,
                ),
                titleWidget: Text(
                  context.l10n.app.semanticDisableTitle,
                  style: type.bodyMedium.dangerText,
                ),
                subtitle: context.l10n.app.semanticDisableMessage,
                onTap: progress == null ? _disable : null,
              ),
            ),
        ],
      ),
    );
  }

  Widget _download(BuildContext context, DownloadProgress progress) {
    final type = context.theme.typography;
    final spec = progress.spec;
    final host = Uri.tryParse(HfHub.resolve(spec.modelHfPath))?.authority;
    final cancel = progress.cancel;
    return MListTile(
      leading: const Icon(LucideIcons.box, size: 16),
      titleWidget: Column(
        crossAxisAlignment: .stretch,
        spacing: 6,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(spec.displayName, style: type.bodyMedium.text),
              ),
              Text(
                [
                  '${(spec.sizeBytes / (1 << 20)).round()} MB',
                  if (spec.id.endsWith('-int8')) 'INT8',
                ].join(' · '),
                style: type.bodySmall.textMuted,
              ),
              Text(
                '${progress.percent}%',
                style: type.bodyMedium.emphasized.text,
              ),
            ],
          ),
          Text(
            cancel == null
                ? context.l10n.app.semanticVerifying
                : progress.total <= 0
                ? progress.label(context.l10n)
                : context.l10n.app.semanticDownloadBytes(
                    received: (progress.received / (1 << 20)).round(),
                    total: (progress.total / (1 << 20)).round(),
                  ),
            style: type.bodySmall.textMuted,
          ),
          MProgressBar(value: progress.fraction),
          Row(
            children: [
              Expanded(
                child: Text(
                  host ?? '',
                  style: type.bodySmall.textMuted,
                  overflow: .ellipsis,
                ),
              ),
              if (cancel != null)
                MButton(
                  label: context.l10n.app.semanticCancelDownload,
                  variant: .danger,
                  size: .small,
                  onPressed: cancel.cancel,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
