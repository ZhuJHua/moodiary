library;

import 'package:flutter/services.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/model_resolver.dart';
import 'package:moodiary_assistant/src/presentation/catalog_error.dart';
import 'package:moodiary_assistant/src/presentation/provider_logo.dart';
import 'package:moodiary_assistant/src/presentation/reasoning_label.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

part 'desktop_model_picker.dart';

typedef GlobalModelChoice = ({
  String providerId,
  String modelId,
  String? level,
});

typedef ProviderModels = ({
  LlmProvider provider,
  List<ModelOption> options,
  bool hasKey,
});

Future<String?> showModelPicker(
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

Future<GlobalModelChoice?> showGlobalModelPicker(
  BuildContext context, {
  required List<ProviderModels> groups,
  required String providerId,
  required String modelId,
  required String? level,
  required int catalogUpdatedAt,
  required Future<List<ProviderModels>> Function() onDownloadCatalog,
  required VoidCallback onManageProviders,
  required ValueChanged<LlmProvider> onFillKey,
}) {
  return MSheet.show<GlobalModelChoice>(
    context,
    builder: (sheetContext) => _GlobalModelPickerBody(
      groups: groups,
      providerId: providerId,
      modelId: modelId,
      level: level,
      catalogUpdatedAt: catalogUpdatedAt,
      onDownloadCatalog: onDownloadCatalog,
      onManageProviders: onManageProviders,
      onFillKey: onFillKey,
    ),
  );
}

class _GlobalModelPickerBody extends StatefulWidget {
  final List<ProviderModels> groups;
  final String providerId;
  final String modelId;
  final String? level;
  final int catalogUpdatedAt;
  final Future<List<ProviderModels>> Function() onDownloadCatalog;
  final VoidCallback onManageProviders;
  final ValueChanged<LlmProvider> onFillKey;

  const _GlobalModelPickerBody({
    super.key,
    required this.groups,
    required this.providerId,
    required this.modelId,
    required this.level,
    required this.catalogUpdatedAt,
    required this.onDownloadCatalog,
    required this.onManageProviders,
    required this.onFillKey,
  });

  @override
  State<_GlobalModelPickerBody> createState() =>
      _GlobalModelPickerBodyState<_GlobalModelPickerBody>();
}

typedef _ModelGroup = ({
  ProviderModels group,
  List<ModelOption> options,
  String? missingId,
});

class _GlobalModelPickerBodyState<T extends _GlobalModelPickerBody>
    extends State<T> {
  final _search = TextEditingController();
  final _currentKey = GlobalKey();

  late List<ProviderModels> _groups = widget.groups;
  late int _catalogUpdatedAt = widget.catalogUpdatedAt;
  late String _providerId = widget.providerId;
  late String _modelId = widget.modelId;
  late String? _level = widget.level;
  String _query = '';
  bool _downloading = false;
  String? _downloadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _currentKey.currentContext;
      if (context != null && mounted) {
        Scrollable.ensureVisible(context, alignment: 0.2);
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _catalogMissing =>
      _groups.any((g) => g.provider.isPreset && g.options.isEmpty);

  int get _totalOptions {
    var n = 0;
    for (final g in _groups) {
      n += g.options.length;
    }
    return n;
  }

  ModelOption? _optionOf(String providerId, String modelId) {
    for (final g in _groups) {
      if (g.provider.id != providerId) continue;
      for (final o in g.options) {
        if (o.id == modelId) return o;
      }
    }
    return null;
  }

  List<_ModelGroup> get _visibleGroups {
    final q = _query.trim().toLowerCase();
    bool matches(ModelOption o) =>
        q.isEmpty ||
        o.id.toLowerCase().contains(q) ||
        o.label.toLowerCase().contains(q);
    final groups = <_ModelGroup>[];
    for (final g in _groups) {
      final isCurrentProvider = g.provider.id == widget.providerId;
      final matched = [
        for (final o in g.options)
          if (matches(o)) o,
      ];
      final pinnedMissing =
          isCurrentProvider &&
          widget.modelId.isNotEmpty &&
          _optionOf(widget.providerId, widget.modelId) == null &&
          matches(
            ModelOption(
              id: widget.modelId,
              label: widget.modelId,
              preset: null,
              levels: const [],
            ),
          );
      if (matched.isEmpty && !pinnedMissing && q.isNotEmpty) continue;
      if (pinnedMissing) {
        matched.insert(
          0,
          ModelOption(
            id: widget.modelId,
            label: widget.modelId,
            preset: null,
            levels: const [],
          ),
        );
      }
      final catalogLoaded = !g.provider.isPreset || g.options.isNotEmpty;
      groups.add((
        group: g,
        options: matched,
        missingId: pinnedMissing && catalogLoaded ? widget.modelId : null,
      ));
    }
    return groups;
  }

  void _pick(LlmProvider provider, ModelOption option) {
    setState(() {
      _providerId = provider.id;
      _modelId = option.id;
    });
  }

  void _pickLevel(String? level) {
    setState(() => _level = level);
  }

  Future<void> _download() async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _downloadError = null;
    });
    final l10n = context.l10n;
    try {
      final groups = await widget.onDownloadCatalog();
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _catalogUpdatedAt = DateTime.now().millisecondsSinceEpoch;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _downloadError = assistantNetworkErrorText(e, l10n));
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _leave(VoidCallback then) {
    Navigator.of(context).pop();
    then();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typography = context.theme.typography;
    final groups = _visibleGroups;
    final levels = _optionOf(_providerId, _modelId)?.levels ?? const <String>[];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .62,
      ),
      child: MSheetScaffold<GlobalModelChoice>(
        title: l10n.assistant.modelProviderPickModel,
        icon: LucideIcons.cpu,
        actions: [
          MAction(label: l10n.common.cancel, role: .cancel),
          MAction(
            label: l10n.common.ok,
            role: .confirm,
            isPrimary: true,
            value: (providerId: _providerId, modelId: _modelId, level: _level),
          ),
        ],
        slivers: [
          if (_totalOptions > 6)
            SliverToBoxAdapter(
              child: Padding(
                padding: const .only(bottom: 8),
                child: MField(
                  controller: _search,
                  hintText: l10n.assistant.modelProviderSearchModelHint,
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
            ),
          if (_catalogMissing)
            SliverToBoxAdapter(
              child: _CatalogRow(
                busy: _downloading,
                error: _downloadError,
                onDownload: _download,
              ),
            ),
          if (groups.isEmpty)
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
            for (final (:group, :options, :missingId) in groups) ...[
              SliverToBoxAdapter(
                child: _ProviderHeader(
                  provider: group.provider,
                  hasKey: group.hasKey,
                  empty: group.options.isEmpty,
                  onFillKey: () =>
                      _leave(() => widget.onFillKey(group.provider)),
                ),
              ),
              if (options.isNotEmpty)
                MSliverSettingGroup(
                  color: context.theme.colors.fill,
                  children: [
                    for (final option in options)
                      _ModelTile(
                        key:
                            option.id == widget.modelId &&
                                group.provider.id == widget.providerId
                            ? _currentKey
                            : null,
                        option: option,
                        selected:
                            group.provider.id == _providerId &&
                            option.id == _modelId,
                        missing: option.id == missingId,
                        onTap: group.hasKey
                            ? () => _pick(group.provider, option)
                            : null,
                        below:
                            group.provider.id == _providerId &&
                                option.id == _modelId &&
                                levels.isNotEmpty
                            ? _LevelChips(
                                levels: levels,
                                stored: _level,
                                onChanged: _pickLevel,
                              )
                            : null,
                      ),
                  ],
                ),
            ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const .only(top: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _catalogUpdatedAt > 0
                          ? l10n.assistant.modelCatalogUpdatedAt(
                              time: TimeFormat.listDateTime(
                                DateTime.fromMillisecondsSinceEpoch(
                                  _catalogUpdatedAt,
                                ),
                              ),
                            )
                          : l10n.assistant.llmPickerDataSource,
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: typography.labelSmall.textMuted,
                    ),
                  ),
                  MInkWell.fade(
                    onTap: () => _leave(widget.onManageProviders),
                    child: Padding(
                      padding: const .symmetric(horizontal: 8, vertical: 6),
                      child: Text(
                        '${l10n.assistant.modelProviderManage} →',
                        style: typography.labelMedium.emphasized.accentText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogRow extends StatelessWidget {
  final bool busy;
  final String? error;
  final VoidCallback onDownload;

  const _CatalogRow({
    required this.busy,
    required this.error,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    return Padding(
      padding: const .only(bottom: 8),
      child: MSurface(
        color: scheme.fill,
        padding: const .symmetric(horizontal: 12, vertical: 10),
        onTap: busy ? null : onDownload,
        child: Row(
          children: [
            if (busy)
              const MSpinner(size: MSpinner.sm)
            else
              Icon(
                LucideIcons.cloudDownload,
                size: 18,
                color: scheme.accentText,
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                mainAxisSize: .min,
                children: [
                  Text(
                    l10n.assistant.modelCatalogDownload,
                    style: typography.labelLarge.emphasized.text,
                  ),
                  Text(
                    error ?? l10n.assistant.modelCatalogMissing,
                    style: error == null
                        ? typography.bodySmall.textMuted
                        : typography.bodySmall.dangerText,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProviderHeader extends StatelessWidget {
  final LlmProvider provider;
  final bool hasKey;
  final bool empty;
  final VoidCallback onFillKey;

  const _ProviderHeader({
    required this.provider,
    required this.hasKey,
    required this.empty,
    required this.onFillKey,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typography = context.theme.typography;
    return Padding(
      padding: const .only(top: 8, bottom: 6, left: 2),
      child: Row(
        children: [
          ProviderLogo(
            logoUrl: ProviderLogo.urlOf(provider.presetId),
            size: 20,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              provider.name,
              maxLines: 1,
              overflow: .ellipsis,
              style: typography.labelLarge.emphasized.textMuted,
            ),
          ),
          if (empty && !provider.isPreset) ...[
            const SizedBox(width: 6),
            Text(
              l10n.assistant.modelListEmpty,
              style: typography.labelSmall.textMuted,
            ),
          ],
          if (!hasKey) ...[
            const SizedBox(width: 6),
            MTag(
              icon: LucideIcons.keyRound,
              label: l10n.assistant.modelProviderNoKey,
            ),
            MInkWell.fade(
              onTap: onFillKey,
              child: Padding(
                padding: const .symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  '${l10n.assistant.modelProviderFillKey} →',
                  style: typography.labelSmall.emphasized.accentText,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LevelChips extends StatelessWidget {
  final List<String> levels;
  final String? stored;
  final ValueChanged<String?> onChanged;

  const _LevelChips({
    required this.levels,
    required this.stored,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final effective = effectiveReasoningLevel(stored: stored, levels: levels);
    final off = stored == reasoningOffValue;
    return Padding(
      padding: const .only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final level in levels)
            MChip(
              label: reasoningLevelLabel(level, l10n),
              selected: !off && level == effective,
              onTap: () => onChanged(level),
            ),
          MChip(
            label: l10n.assistant.reasoningOff,
            selected: off,
            onTap: () => onChanged(reasoningOffValue),
          ),
        ],
      ),
    );
  }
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

  List<ModelOption> get _visible {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.options;
    return [
      for (final o in widget.options)
        if (o.id.toLowerCase().contains(q) || o.label.toLowerCase().contains(q))
          o,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typography = context.theme.typography;
    final visible = _visible;
    final desktop = context.theme.density.mode == .pointer;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .62,
      ),
      child: MSheetScaffold<String>(
        title: l10n.assistant.modelProviderPickModel,
        showCloseButton: true,
        subtitle: desktop
            ? [
                widget.providerName,
                l10n.desktop.availableModels(
                  count: widget.options.where((o) => !o.deprecated).length,
                ),
              ].join(' · ')
            : widget.providerName,
        leadingAction: desktop
            ? Text(
                l10n.desktop.modelChoiceHint,
                style: typography.bodySmall.textMuted,
              )
            : null,
        icon: LucideIcons.cpu,
        actions: [MAction(label: l10n.common.cancel, role: .cancel)],
        slivers: [
          if (desktop || widget.options.length > 6)
            SliverToBoxAdapter(
              child: Padding(
                padding: const .only(bottom: 8),
                child: MField(
                  controller: _search,
                  autofocus: desktop,
                  leading: desktop
                      ? const Icon(LucideIcons.search, size: 16)
                      : null,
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
                  if (desktop)
                    _DesktopModelTile(
                      option: option,
                      selected: option.id == widget.modelId,
                    )
                  else
                    _ModelTile(
                      option: option,
                      selected: option.id == widget.modelId,
                      missing: false,
                      onTap: () => Navigator.of(context).pop(option.id),
                      below: null,
                    ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ModelTile extends StatelessWidget {
  final ModelOption option;
  final bool selected;
  final bool missing;
  final VoidCallback? onTap;
  final Widget? below;

  const _ModelTile({
    super.key,
    required this.option,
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
        if (_formatContext(preset.contextLimit) case final ctx?)
          MTag(icon: LucideIcons.chevronsUpDown, label: ctx),
        if (_formatPrice(preset.inputCost, preset.outputCost) case final price?)
          MTag(icon: LucideIcons.banknote, label: price),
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

String? _formatContext(int? n) {
  if (n == null || n <= 0) return null;
  if (n >= 1000000) {
    final m = n / 1000000;
    return '${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
  }
  if (n >= 1000) return '${(n / 1000).round()}K';
  return '$n';
}

String? _formatPrice(num? input, num? output) {
  if (input == null && output == null) return null;
  String f(num? v) => v == null ? '?' : '\$${_trimNum(v)}';
  return '${f(input)}/${f(output)}';
}

String _trimNum(num v) {
  var s = v.toStringAsFixed(2);
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return s;
}
