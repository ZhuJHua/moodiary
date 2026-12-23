import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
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
import 'assistant_summary_tile.dart';

class MobileServicesPage extends ConsumerWidget {
  const MobileServicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.app.services)),
      body: Padding(
        padding: const .symmetric(horizontal: 8.0),
        child: CustomScrollView(
          slivers: [
            const _AiSection(),
            const _ModelDownloadSection(),
            const _SemanticSection(),
            const _QweatherSection(),
            const _MapSection(),
            SliverGap(context.safeBottom),
          ],
        ),
      ),
    );
  }
}

class _AiSection extends ConsumerWidget {
  const _AiSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(kvValueProvider(MoodiaryKVs.assistantEnabled))) {
      return const SliverToBoxAdapter();
    }
    return MSliverSettingGroup(
      title: context.l10n.app.servicesAssistant,
      children: const [AssistantSummaryTile()],
    );
  }
}

class _ModelDownloadSection extends ConsumerWidget {
  const _ModelDownloadSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(kvValueProvider(MoodiaryKVs.modelDownloadEndpoint));
    final endpoint = value.trim();
    final host = Uri.parse(HfHub.normalize(endpoint)).authority;
    final subtitle = endpoint.isEmpty
        ? '${context.l10n.app.servicesHfOfficial} · $host'
        : '${context.l10n.common.custom} · $host';
    return MSliverSettingGroup(
      title: context.l10n.app.servicesModelDownload,
      children: [
        Builder(
          builder: (tileContext) => MListTile(
            leading: Icon(
              LucideIcons.download,
              color: context.theme.colors.textMuted,
            ),
            title: context.l10n.app.servicesHfEndpoint,
            subtitle: subtitle,
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () => _pickEndpoint(tileContext, endpoint),
          ),
        ),
      ],
    );
  }

  Future<void> _pickEndpoint(BuildContext tileContext, String endpoint) async {
    final custom = await MMenu.show<bool>(
      tileContext,
      alignEnd: true,
      selected: endpoint.isNotEmpty,
      entries: [
        MMenuEntry(
          value: false,
          label: tileContext.l10n.app.servicesHfOfficial,
          subtitle: Uri.parse(HfHub.officialEndpoint).host,
        ),
        MMenuEntry(
          value: true,
          label: tileContext.l10n.app.servicesHfCustomAddress,
          subtitle: endpoint.isEmpty
              ? tileContext.l10n.app.servicesHfCustomHint
              : endpoint,
        ),
      ],
    );
    if (custom == null || !tileContext.mounted) return;
    await applyEndpoint(tileContext, endpoint, custom);
  }
}

class _SemanticSection extends ConsumerStatefulWidget {
  const _SemanticSection();

  @override
  ConsumerState<_SemanticSection> createState() => _SemanticSectionState();
}

class _SemanticSectionState extends ConsumerState<_SemanticSection> {
  late final _manager = ref.read(embeddingModelManagerProvider);

  bool _rebuilding = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    ref.watch(kvValueProvider(MoodiaryKVs.embeddingModelId));
    final active = _manager.active;
    return MSliverSettingGroup(
      title: context.l10n.app.semanticTitle,
      children: [
        MListSubgroup(
          parent: MListTile(
            leading: Icon(LucideIcons.sparkles, color: scheme.textMuted),
            title: context.l10n.app.semanticModelTitle,
            subtitle: active?.displayName ?? context.l10n.app.semanticStateOff,
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: _openPicker,
          ),
          children: [
            if (active != null)
              MListTile(
                title: context.l10n.app.semanticRebuildTitle,
                subtitle: context.l10n.app.semanticRebuildSubtitle,
                trailing: _rebuilding
                    ? const MSpinner()
                    : const Icon(LucideIcons.chevronRight),
                onTap: _rebuilding ? null : _rebuild,
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _openPicker() async {
    await MSheet.show<void>(
      context,
      builder: (_) => _ModelPickerSheet(manager: _manager),
    );
    if (mounted) setState(() {});
  }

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
}

class _ModelPickerSheet extends ConsumerStatefulWidget {
  final EmbeddingModelManager manager;

  const _ModelPickerSheet({required this.manager});

  @override
  ConsumerState<_ModelPickerSheet> createState() => _ModelPickerSheetState();
}

class _ModelPickerSheetState extends ConsumerState<_ModelPickerSheet> {
  DownloadProgress? _local;
  DownloadProgress? get _progress => _local;
  String? get _downloadingId => _progress?.spec.id;
  EmbeddingModelManager get _manager => widget.manager;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final active = _manager.active;
    return MSheetScaffold<void>(
      title: context.l10n.app.semanticPickTitle,
      icon: LucideIcons.cpu,
      child: MListGroup(
        showLeadingIcons: true,
        children: [
          for (final spec in embeddingModelCatalog)
            EmbeddingModelTile(
              spec: spec,
              manager: _manager,
              progress: _progress,
              isActive: spec.id == active?.id,
              onDelete: () => _delete(spec),
              onActivate: () => _activate(spec),
            ),
          if (active != null)
            MListTile(
              leading: Icon(LucideIcons.circleOff, color: scheme.danger.text),
              title: context.l10n.app.semanticDisableTitle,
              onTap: _downloadingId != null ? null : _disable,
            ),
        ],
      ),
    );
  }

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
    final result = await _actions.activate(
      spec,
      downloaded: downloaded,
      publish: (progress) {
        if (mounted) setState(() => _local = progress);
      },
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
        if (mounted) Navigator.of(context).pop();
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
}

class _QweatherSection extends ConsumerWidget {
  const _QweatherSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.theme.colors;
    return MSliverSettingGroup(
      title: context.l10n.app.servicesQweather,
      children: [
        _SecretKvTile(
          kv: .qweatherKey,
          title: context.l10n.assistant.modelProviderApiKey,
          leading: Icon(LucideIcons.key, color: scheme.textMuted),
        ),
        _KvTile(
          kv: .qweatherApiHost,
          title: context.l10n.app.servicesApiHost,
          subtitleWhenEmpty: context.l10n.app.servicesQweatherHostHint,
          leading: Icon(LucideIcons.server, color: scheme.textMuted),
        ),
      ],
    );
  }
}

class _MapSection extends ConsumerWidget {
  const _MapSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.theme.colors;
    final value = ref.watch(kvValueProvider(MoodiaryKVs.mapTileSource));
    final source = MapTileSource.of(value);
    return MSliverSettingGroup(
      title: context.l10n.app.servicesMap,
      children: [
        MListSubgroup(
          parent: MListTile.select<MapTileSource>(
            leading: Icon(LucideIcons.layers, color: scheme.textMuted),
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
              _SecretKvTile(
                kv: .tiandituKey,
                title: context.l10n.diary.mapTiandituKey,
              ),
          ],
        ),
      ],
    );
  }
}

class _KvTile extends ConsumerWidget {
  final MoodiaryKVs<String> kv;
  final String title;
  final Widget? leading;
  final String? subtitleWhenEmpty;

  const _KvTile({
    required this.kv,
    required this.title,
    this.leading,
    this.subtitleWhenEmpty,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(kvValueOrProvider(kv, ''));
    return SettingInputTile(
      title: title,
      leading: leading,
      value: value,
      subtitle: value.isEmpty
          ? (subtitleWhenEmpty ?? context.l10n.common.notConfigured)
          : context.l10n.common.configured,
      onValue: (v) async {
        kv.set(v);
        toast.success(message: l10n.app.servicesSaved);
      },
    );
  }
}

class _SecretKvTile extends ConsumerWidget {
  final MoodiarySecureKVs kv;
  final String title;
  final Widget? leading;

  const _SecretKvTile({required this.kv, required this.title, this.leading});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(secretKvProvider(kv)).value ?? '';
    return SettingInputTile(
      title: title,
      leading: leading,
      value: value,
      subtitle: value.isEmpty
          ? context.l10n.common.notConfigured
          : context.l10n.common.configured,
      onValue: (v) async {
        try {
          await kv.set(v);
        } catch (e, s) {
          logger.e('保存 $kv 失败', error: e, stackTrace: s);
          toast.error(message: l10n.app.servicesSaveFailed);
          return;
        }
        if (!context.mounted) return;
        ref.invalidate(secretKvProvider(kv));
        toast.success(message: l10n.app.servicesSaved);
      },
    );
  }
}
