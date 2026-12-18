part of 'services_page.dart';

class DesktopServicesPage extends ConsumerWidget {
  const DesktopServicesPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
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
    return DesktopSettingsPage(
      title: t.app.services,
      slivers: [
        const _DesktopSemanticSection(),
        MSliverSettingGroup(
          title: t.app.servicesModelDownload,
          children: [
            MListTile.select<bool>(
              title: t.app.servicesHfEndpoint,
              subtitle:
                  Uri.tryParse(HfHub.normalize(endpoint))?.authority ??
                  endpoint,
              value: endpoint.isNotEmpty,
              options: [
                MSelectOption(value: false, label: t.app.servicesHfOfficial),
                MSelectOption(value: true, label: t.common.custom),
              ],
              onChanged: transferring
                  ? null
                  : (custom) => _ModelDownloadSection._applyEndpoint(
                      context,
                      endpoint,
                      custom,
                    ),
            ),
            if (endpoint.isNotEmpty)
              MListTile(
                title: t.app.servicesHfCustomAddress,
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: transferring
                    ? null
                    : () => _ModelDownloadSection._applyEndpoint(
                        context,
                        endpoint,
                        true,
                      ),
              ),
          ],
        ),
        MSliverSettingGroup(
          title: t.app.servicesQweather,
          children: [
            _DesktopSecretTile(
              kv: .qweatherKey,
              title: t.assistant.modelProviderApiKey,
            ),
            MListTile(
              title: t.desktop.apiHost,
              secondaryTrailing: _ServiceValue(host),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () async {
                final value = await MAlert.prompt(
                  context,
                  title: t.desktop.apiHost,
                  initialValue: host,
                  hintText: t.app.servicesQweatherHostHint,
                  confirmLabel: t.common.save,
                  showCloseButton: true,
                );
                if (value == null) return;
                MoodiaryKVs.qweatherApiHost.set(value);
                toast.success(message: t.app.servicesSaved);
              },
            ),
          ],
        ),
        MSliverSettingGroup(
          title: t.app.servicesMap,
          children: [
            MListTile.select<MapTileSource>(
              title: t.diary.mapSource,
              value: source,
              placeholder: t.common.notConfigured,
              options: [
                for (final item in MapTileSource.values)
                  MSelectOption(value: item, label: item.label),
              ],
              onChanged: (next) => MoodiaryKVs.mapTileSource.set(next.name),
            ),
            if (source == .tianditu)
              _DesktopSecretTile(
                kv: .tiandituKey,
                title: t.diary.mapTiandituKey,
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
    final t = context.l10n;
    final secret = ref.watch(secretKvProvider(kv));
    final value = secret.value ?? '';
    final weather = kv == .qweatherKey;
    return MListTile(
      title: title,
      secondaryTrailing: secret.isLoading
          ? const MSpinner()
          : _ServiceValue(
              secret.hasError
                  ? t.common.loadFailed
                  : value.isEmpty
                  ? ''
                  : t.common.configured,
            ),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: secret.isLoading
          ? null
          : () async {
              final result = await MAlert.prompt(
                context,
                title: weather ? t.desktop.weatherKey : title,
                icon: LucideIcons.key,
                message: weather ? t.desktop.weatherKeyHint : null,
                label: title,
                initialValue: value,
                obscureText: true,
                showClear: true,
                showCloseButton: true,
                helperText: t.desktop.clearKeyHint,
                confirmLabel: t.common.save,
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
                toast.success(message: t.app.servicesSaved);
              } catch (e, s) {
                logger.e('保存 $kv 失败', error: e, stackTrace: s);
                toast.error(message: t.app.servicesSaveFailed);
              }
            },
    );
  }
}

class _DesktopSemanticSection extends _SemanticSection {
  const _DesktopSemanticSection();
  @override
  ConsumerState<_SemanticSection> createState() => _DesktopSemanticState();
}

class _DesktopSemanticState extends _SemanticSectionState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    ref.watch(kvValueProvider(MoodiaryKVs.embeddingModelId));
    final active = _manager.active;
    final progress = ref.watch(embeddingTransferProvider);
    return MSliverSettingGroup(
      title: t.app.semanticTitle,
      first: true,
      children: [
        MListTile(
          title: t.app.semanticModelTitle,
          secondaryTrailing: _ServiceValue(
            progress == null
                ? active?.displayName ?? t.app.semanticStateOff
                : progress.cancel == null
                ? t.app.semanticVerifying
                : t.app.semanticDownloading(percent: progress.percent),
          ),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: _openPicker,
        ),
        if (active != null)
          MListTile(
            title: t.app.semanticRebuildTitle,
            subtitle: t.app.semanticRebuildSubtitle,
            trailing: MButton(
              label: t.desktop.rebuildIndex,
              variant: .neutral,
              busy: _rebuilding,
              onPressed: progress == null ? _rebuild : null,
            ),
          ),
      ],
    );
  }

  @override
  Future<void> _openPicker() => MSheet.show<void>(
    context,
    width: 520,
    builder: (_) => _DesktopEmbeddingPicker(manager: _manager),
  );
}

class _DesktopEmbeddingPicker extends _ModelPickerSheet {
  const _DesktopEmbeddingPicker({required super.manager});
  @override
  ConsumerState<_ModelPickerSheet> createState() =>
      _DesktopEmbeddingPickerState();
}

class _DesktopEmbeddingPickerState extends _ModelPickerSheetState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final type = context.theme.typography;
    final progress = ref.watch(embeddingTransferProvider);
    ref.watch(kvValueProvider(MoodiaryKVs.embeddingModelId));
    final active = _manager.active;
    return MSheetScaffold<void>(
      title: t.app.semanticPickTitle,
      subtitle: t.desktop.modelPrivacy,
      showCloseButton: true,
      icon: LucideIcons.cpu,
      actions: [MAction(label: t.common.close, role: .cancel)],
      leadingAction: progress == null
          ? null
          : Text(t.desktop.backgroundDownload, style: type.bodySmall.textMuted),
      child: MListGroup(
        showLeadingIcons: true,
        children: [
          for (final spec in embeddingModelCatalog)
            if (progress != null && progress.spec.id == spec.id)
              _download(context, progress)
            else
              _modelTile(context, spec, isActive: spec.id == active?.id),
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
                  t.app.semanticDisableTitle,
                  style: type.bodyMedium.dangerText,
                ),
                subtitle: t.app.semanticDisableMessage,
                onTap: progress == null ? _disable : null,
              ),
            ),
        ],
      ),
    );
  }

  Widget _download(BuildContext context, DownloadProgress progress) {
    final t = context.l10n;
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
                ? t.app.semanticVerifying
                : progress.total <= 0
                ? progress.label(t)
                : t.desktop.downloadBytes(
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
                  label: t.app.semanticCancelDownload,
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
