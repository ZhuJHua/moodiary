part of 'model_picker_sheet.dart';

class _DesktopModelTile extends StatelessWidget {
  const _DesktopModelTile({required this.option, required this.selected});
  final ModelOption option;
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final a = context.l10n.assistant;
    final type = context.theme.typography;
    final preset = option.preset;
    final details = [
      if (preset != null) ...[
        if (preset.toolCall) a.tool,
        if (preset.reasoning) a.modelProviderBadgeReasoning,
        if (preset.acceptsImage) a.modelProviderBadgeVision,
        ?_formatContext(preset.contextLimit),
        ?_formatPrice(preset.inputCost, preset.outputCost),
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
            ? Text(a.modelDeprecated, style: type.bodySmall.textMuted)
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

class DesktopChatModelPicker extends _GlobalModelPickerBody {
  const DesktopChatModelPicker({
    required super.groups,
    required super.providerId,
    required super.modelId,
    required super.level,
    required super.catalogUpdatedAt,
    required super.onDownloadCatalog,
    required super.onManageProviders,
    required super.onFillKey,
    required this.onChoice,
    super.key,
  });

  final Future<bool> Function(GlobalModelChoice choice, bool close) onChoice;

  @override
  State<DesktopChatModelPicker> createState() => _DesktopPickerState();
}

class _DesktopPickerState
    extends _GlobalModelPickerBodyState<DesktopChatModelPicker> {
  bool _applying = false;

  Future<void> _confirm({bool close = true}) async {
    if (_applying) return;
    _applying = true;
    try {
      final applied = await widget.onChoice((
        providerId: _providerId,
        modelId: _modelId,
        level: _level,
      ), close);
      if (mounted && !applied) {
        setState(() {
          _providerId = widget.providerId;
          _modelId = widget.modelId;
          _level = widget.level;
        });
      }
    } finally {
      _applying = false;
    }
  }

  void _moveLevel(int step) {
    final levels = _optionOf(_providerId, _modelId)?.levels;
    if (levels == null || levels.isEmpty) return;
    final values = [...levels, reasoningOffValue];
    final current = effectiveReasoningLevel(stored: _level, levels: levels);
    final index = values.indexOf(current.isEmpty ? reasoningOffValue : current);
    _pickLevel(values[(index + step) % values.length]);
  }

  void _move(int step) {
    final choices = [
      for (final g in _visibleGroups)
        if (g.group.hasKey)
          for (final o in g.options)
            if (!o.deprecated && o.id != g.missingId) (g.group.provider, o),
    ];
    if (choices.isEmpty) return;
    final index = choices.indexWhere(
      (c) => c.$1.id == _providerId && c.$2.id == _modelId,
    );
    final (provider, option) =
        choices[(index + step).clamp(0, choices.length - 1)];
    _pick(provider, option);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _currentKey.currentContext;
      if (target != null) Scrollable.ensureVisible(target, alignment: 0.4);
    });
  }

  Widget _row(ProviderModels group, ModelOption option, bool missing) {
    final theme = context.theme;
    final a = context.l10n.assistant;
    final selected = group.provider.id == _providerId && option.id == _modelId;
    final enabled = group.hasKey && !option.deprecated && !missing;
    final preset = option.preset;
    final tags = [
      if (preset?.toolCall ?? group.provider.toolCall) a.tool,
      if (preset?.reasoning ?? group.provider.reasoning)
        a.modelProviderBadgeReasoning,
      if (preset?.acceptsImage ?? group.provider.attachment)
        a.modelProviderBadgeVision,
      if (preset != null) ...[
        ?_formatContext(preset.contextLimit),
        ?_formatPrice(preset.inputCost, preset.outputCost),
      ],
      if (missing) a.modelNotInCatalog,
      if (option.deprecated) a.modelDeprecated,
    ];
    return Opacity(
      key: selected ? _currentKey : null,
      opacity: enabled ? 1 : theme.states.disabledOpacity,
      child: MInkWell(
        backgroundColor: selected ? theme.colors.fill : MColors.transparent,
        borderRadius: BorderRadius.circular(theme.containerRadius(.group)),
        onTap: enabled
            ? () {
                _pick(group.provider, option);
                _confirm(close: option.levels.isEmpty);
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: .start,
            spacing: 5,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      option.label,
                      style: theme.typography.bodyMedium.emphasized.text,
                      maxLines: 1,
                      overflow: .ellipsis,
                    ),
                  ),
                  if (selected)
                    Icon(
                      LucideIcons.check,
                      size: 16,
                      color: theme.colors.accentText,
                    ),
                ],
              ),
              if (option.label != option.id)
                Text(option.id, style: theme.typography.labelSmall.textMuted),
              if (tags.isNotEmpty)
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [for (final tag in tags) MTag(label: tag)],
                ),
              if (selected && enabled && option.levels.isNotEmpty)
                _LevelChips(
                  levels: option.levels,
                  stored: _level,
                  onChanged: (level) {
                    _pickLevel(level);
                    _confirm(close: false);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = context.l10n.assistant;
    final type = context.theme.typography;
    final groups = _visibleGroups;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          CallbackShortcuts(
            bindings: {
              if (_query.isEmpty) ...{
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                    _moveLevel(-1),
                const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                    _moveLevel(1),
              },
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _move(1),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _move(-1),
            },
            child: MField(
              controller: _search,
              autofocus: true,
              hintText: a.modelProviderSearchModelHint,
              leading: const Icon(LucideIcons.search, size: 14),
              onChanged: (q) => setState(() => _query = q),
              onSubmitted: (_) {
                bool available() => groups.any(
                  (g) =>
                      g.group.hasKey &&
                      g.group.provider.id == _providerId &&
                      g.options.any(
                        (o) =>
                            o.id == _modelId &&
                            !o.deprecated &&
                            o.id != g.missingId,
                      ),
                );
                if (!available()) _move(1);
                if (available()) _confirm();
              },
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  if (_catalogMissing)
                    _CatalogRow(
                      busy: _downloading,
                      error: _downloadError,
                      onDownload: _download,
                    ),
                  if (groups.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        a.modelProviderNoModelMatch,
                        style: type.bodySmall.textMuted,
                      ),
                    ),
                  for (final g in groups) ...[
                    _ProviderHeader(
                      provider: g.group.provider,
                      hasKey: g.group.hasKey,
                      empty: g.group.options.isEmpty,
                      onFillKey: () => widget.onFillKey(g.group.provider),
                    ),
                    for (final option in g.options)
                      _row(g.group, option, option.id == g.missingId),
                  ],
                ],
              ),
            ),
          ),
          const MDivider(),
          Row(
            children: [
              Expanded(
                child: Text(
                  _catalogUpdatedAt > 0
                      ? a.modelCatalogUpdatedAt(
                          time: TimeFormat.listDateTime(
                            DateTime.fromMillisecondsSinceEpoch(
                              _catalogUpdatedAt,
                            ),
                          ),
                        )
                      : a.llmPickerDataSource,
                  style: type.labelSmall.textMuted,
                  overflow: .ellipsis,
                ),
              ),
              MButton(
                label: '${a.modelProviderManage} →',
                variant: .plain,
                size: .sm,
                onPressed: widget.onManageProviders,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
