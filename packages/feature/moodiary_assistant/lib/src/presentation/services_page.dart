import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/desktop.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_ml/moodiary_ml.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../application/embedding_transfer.dart';
import 'assistant_summary_tile.dart';

part 'desktop_services_page.dart';

class ServicesPage extends ConsumerWidget {
  const ServicesPage({super.key});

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
    await _applyEndpoint(tileContext, endpoint, custom);
  }

  static Future<void> _applyEndpoint(
    BuildContext tileContext,
    String endpoint,
    bool custom,
  ) async {
    if (!custom) {
      MoodiaryKVs.modelDownloadEndpoint.set('');
    } else {
      final result = await MAlert.prompt(
        tileContext,
        title: l10n.app.servicesHfCustomAddress,
        message: l10n.app.servicesHfEndpointHelp,
        initialValue: endpoint,
        hintText: HfHub.officialEndpoint,
        keyboardType: TextInputType.url,
      );
      final value = result?.trim() ?? '';
      if (value.isEmpty) return;
      MoodiaryKVs.modelDownloadEndpoint.set(value);
    }
    toast.success(message: l10n.app.servicesSaved);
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
        MListTile(
          leading: Icon(LucideIcons.sparkles, color: scheme.textMuted),
          title: context.l10n.app.semanticModelTitle,
          subtitle: active?.displayName ?? context.l10n.app.semanticStateOff,
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: _openPicker,
        ),
        if (active != null)
          MListTile(
            leading: Icon(LucideIcons.refreshCw, color: scheme.textMuted),
            title: context.l10n.app.semanticRebuildTitle,
            subtitle: context.l10n.app.semanticRebuildSubtitle,
            trailing: _rebuilding
                ? const MSpinner()
                : const Icon(LucideIcons.chevronRight),
            onTap: _rebuilding ? null : _rebuild,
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
      final count = await ref.read(embedIndexServiceProvider).rebuildAll();
      toast.success(message: l10n.app.semanticRebuildDone(count: count));
    } catch (e, s) {
      logger.e('semantic rebuild failed', error: e, stackTrace: s);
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

extension on DownloadProgress {
  double get fraction {
    final bytes = total > 0 ? total : spec.sizeBytes;
    return bytes > 0 ? (received / bytes).clamp(0.0, 1.0) : 0;
  }

  int get percent => (fraction * 100).round();
  String label(Translations t) => total <= 0
      ? t.app.semanticDownloading(percent: percent)
      : t.app.semanticDownloadProgress(
          percent: percent,
          received: (received / (1 << 20)).round(),
          total: (total / (1 << 20)).round(),
        );
}

class _ModelPickerSheetState extends ConsumerState<_ModelPickerSheet> {
  DownloadProgress? _local;
  DownloadProgress? get _progress => widget is _DesktopEmbeddingPicker
      ? ref.read(embeddingTransferProvider)
      : _local;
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
            _modelTile(context, spec, isActive: spec.id == active?.id),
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

  Widget _modelTile(
    BuildContext context,
    EmbeddingModelSpec spec, {
    required bool isActive,
  }) {
    final scheme = context.theme.colors;
    final downloading = _downloadingId == spec.id;
    final downloaded = _manager.isDownloaded(spec);
    final sizeMb = (spec.sizeBytes / (1024 * 1024)).round();
    final cancel = _progress?.cancel;
    final subtitle = !downloading
        ? '$sizeMb MB · ${_descOf(context, spec)}'
        : cancel == null
        ? context.l10n.app.semanticVerifying
        : _progress!.label(context.l10n);
    return MListTile(
      leading: Icon(
        isActive ? LucideIcons.circleCheck : LucideIcons.box,
        color: isActive ? scheme.accentText : scheme.textMuted,
      ),
      title: spec.displayName,
      subtitle: subtitle,
      trailing: downloading && cancel != null
          ? MButton(
              label: context.l10n.app.semanticCancelDownload,
              variant: .danger,
              size: .small,
              onPressed: cancel.cancel,
            )
          : downloading
          ? const MSpinner()
          : (downloaded && !isActive)
          ? MIconButton(
              tooltip: context.l10n.common.delete,
              icon: const Icon(LucideIcons.trash2),
              onPressed: () => _delete(spec),
            )
          : null,
      onTap: (isActive || _downloadingId != null)
          ? null
          : () => _activate(spec),
    );
  }

  String _descOf(BuildContext context, EmbeddingModelSpec spec) {
    return switch (spec.id) {
      'qwen3-embedding-0.6b-int8' => context.l10n.app.semanticDescQwen3,
      _ => '',
    };
  }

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
    final transfer = widget is _DesktopEmbeddingPicker
        ? ref.read(embeddingTransferProvider.notifier)
        : null;
    void publish(DownloadProgress? progress) {
      if (transfer != null) {
        transfer.update(progress);
      } else if (mounted) {
        setState(() => _local = progress);
      }
    }

    final manager = _manager;
    CancelToken? token;
    try {
      final index = ref.read(embedIndexServiceProvider);
      if (!downloaded) {
        transfer?.update((spec: spec, cancel: null, received: 0, total: 0));
        token = await manager.createDownloadToken();
      }
      publish((spec: spec, cancel: token, received: 0, total: 0));
      if (token != null) {
        await manager.download(
          spec,
          cancel: token,
          onProgress: (received, total) => publish((
            spec: spec,
            cancel: token,
            received: received,
            total: total,
          )),
        );
        if (token.isCancelled()) return;
        publish((
          spec: spec,
          cancel: null,
          received: spec.sizeBytes,
          total: spec.sizeBytes,
        ));
      }
      await manager.activate(spec);
      unawaited(index.drain());
      toast.success(message: l10n.app.semanticEnabled);
      if (mounted &&
          (transfer == null || ModalRoute.isCurrentOf(context) == true)) {
        Navigator.of(context).pop();
      }
    } catch (e, s) {
      if (token?.isCancelled() ?? false) return;
      logger.e('activate embedding model failed', error: e, stackTrace: s);
      toast.error(
        message: e is HttpException
            ? l10n.app.servicesModelDownloadFailed
            : l10n.app.semanticEnableFailed,
      );
    } finally {
      token?.dispose();
      publish(null);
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
    if (!confirmed) return;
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
    try {
      _manager.deactivate();
      await ref.read(embedIndexServiceProvider).clearAll();
      if (mounted) Navigator.of(context).pop();
    } catch (e, s) {
      logger.e('disable semantic search failed', error: e, stackTrace: s);
    }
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
          title: 'API Key',
          leading: Icon(LucideIcons.key, color: scheme.textMuted),
        ),
        _KvTile(
          kv: .qweatherApiHost,
          title: 'API Host',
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
        MListTile.select<MapTileSource>(
          leading: Icon(LucideIcons.layers, color: scheme.textMuted),
          title: context.l10n.diary.mapSource,
          value: source,
          placeholder: context.l10n.common.notConfigured,
          options: [
            for (final item in MapTileSource.values)
              MSelectOption(value: item, label: item.label),
          ],
          onChanged: (next) => MoodiaryKVs.mapTileSource.set(next.name),
        ),
        if (source == .tianditu)
          _SecretKvTile(
            kv: .tiandituKey,
            title: context.l10n.diary.mapTiandituKey,
            leading: Icon(LucideIcons.key, color: scheme.textMuted),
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
