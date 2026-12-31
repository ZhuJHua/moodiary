import 'package:flutter/services.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/context_window_usage.dart';
import 'package:moodiary_assistant/src/application/model_picker_controller.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/presentation/model/model_picker_widgets.dart';
import 'package:moodiary_assistant/src/presentation/provider/catalog_error.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

class DesktopChatModelPicker extends StatefulWidget {
  final List<ProviderModels> groups;
  final bool pinned;
  final bool localOnly;
  final String providerId;
  final String modelId;
  final String? level;
  final int catalogUpdatedAt;
  final Future<List<ProviderModels>> Function() onDownloadCatalog;
  final VoidCallback onManageProviders;
  final ValueChanged<LlmProvider> onFillKey;
  final int? Function(LlmProvider provider, String modelId)? contextLimitOf;
  const DesktopChatModelPicker({
    required this.groups,
    required this.pinned,
    required this.localOnly,
    required this.providerId,
    required this.modelId,
    required this.level,
    required this.catalogUpdatedAt,
    required this.onDownloadCatalog,
    required this.onManageProviders,
    required this.onFillKey,
    required this.onChoice,
    this.contextLimitOf,
    super.key,
  });

  final Future<bool> Function(GlobalModelChoice choice, bool close) onChoice;

  @override
  State<DesktopChatModelPicker> createState() => _DesktopPickerState();
}

class _DesktopPickerState extends State<DesktopChatModelPicker> {
  final _search = TextEditingController();
  final _currentKey = GlobalKey();

  late final picker = ModelPickerController(
    groups: widget.groups,
    catalogUpdatedAt: widget.catalogUpdatedAt,
    providerId: widget.providerId,
    modelId: widget.modelId,
    level: widget.level,
    onDownloadCatalog: widget.onDownloadCatalog,
  )..addListener(_changed);
  void _changed() => setState(() {});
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
    picker.dispose();
    super.dispose();
  }

  bool _applying = false;

  Future<void> _confirm({bool close = true}) async {
    if (_applying) return;
    _applying = true;
    try {
      final applied = await widget.onChoice(picker.choice, close);
      if (mounted && !applied) {
        picker.reset((
          providerId: widget.providerId,
          modelId: widget.modelId,
          level: widget.level,
        ));
      }
    } finally {
      _applying = false;
    }
  }

  void _moveLevel(int step) {
    final levels = picker.optionOf(picker.providerId, picker.modelId)?.levels;
    if (levels == null || levels.isEmpty) return;
    final values = [...levels, reasoningOffValue];
    final current = effectiveReasoningLevel(
      stored: picker.level,
      levels: levels,
    );
    final index = values.indexOf(current.isEmpty ? reasoningOffValue : current);
    picker.pickLevel(values[(index + step) % values.length]);
  }

  void _move(int step) {
    final choices = [
      for (final g in picker.visibleGroups(widget.providerId, widget.modelId))
        if (g.group.hasKey)
          for (final o in g.options)
            if (!o.deprecated && o.id != g.missingId) (g.group.provider, o),
    ];
    if (choices.isEmpty) return;
    final index = choices.indexWhere(
      (c) => c.$1.id == picker.providerId && c.$2.id == picker.modelId,
    );
    final (provider, option) =
        choices[(index + step).clamp(0, choices.length - 1)];
    picker.pick(provider, option);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _currentKey.currentContext;
      if (target != null) Scrollable.ensureVisible(target, alignment: 0.4);
    });
  }

  Widget _row(ProviderModels group, ModelOption option, bool missing) {
    final theme = context.theme;
    final l10n = context.l10n;
    final selected =
        group.provider.id == picker.providerId && option.id == picker.modelId;
    final enabled = group.hasKey && !option.deprecated && !missing;
    final preset = option.preset;
    final custom = group.provider.isPreset
        ? null
        : group.provider.customModel(option.id);
    final contextLimit =
        preset?.contextLimit ??
        custom?.contextLimit ??
        widget.contextLimitOf?.call(group.provider, option.id);
    final tags = [
      ?option.size,
      if (preset?.toolCall ?? custom?.toolCall ?? group.provider.toolCall)
        l10n.assistant.tool,
      if (preset?.reasoning ?? custom?.reasoning ?? group.provider.reasoning)
        l10n.assistant.modelProviderBadgeReasoning,
      if (preset?.acceptsImage ??
          custom?.attachment ??
          group.provider.attachment)
        l10n.assistant.modelProviderBadgeVision,
      ?formatOptionalContextTokens(contextLimit),
      if (preset != null) ?formatPrice(preset.inputCost, preset.outputCost),
      if (missing) l10n.assistant.modelNotInCatalog,
      if (option.deprecated) l10n.assistant.modelDeprecated,
    ];
    return Opacity(
      key: selected ? _currentKey : null,
      opacity: enabled ? 1 : theme.states.disabledOpacity,
      child: MInkWell(
        backgroundColor: selected ? theme.colors.fill : MColors.transparent,
        hoverColor: selected ? theme.colors.fillHover : theme.colors.fill,
        pressedColor: selected
            ? theme.colors.fillPressed
            : theme.colors.fillHover,
        borderRadius: BorderRadius.circular(theme.containerRadius(.group)),
        onTap: enabled
            ? () {
                picker.pick(group.provider, option);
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
                LevelChips(
                  levels: option.levels,
                  stored: picker.level,
                  onChanged: (level) {
                    picker.pickLevel(level);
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
    final l10n = context.l10n;
    final type = context.theme.typography;
    final groups = picker.visibleGroups(widget.providerId, widget.modelId);
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          CallbackShortcuts(
            bindings: {
              if (picker.query.isEmpty) ...{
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
              hintText: l10n.assistant.modelProviderSearchModelHint,
              leading: const Icon(LucideIcons.search, size: 14),
              onChanged: picker.search,
              onSubmitted: (_) {
                bool available() => groups.any(
                  (g) =>
                      g.group.hasKey &&
                      g.group.provider.id == picker.providerId &&
                      g.options.any(
                        (o) =>
                            o.id == picker.modelId &&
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
                  if (picker.catalogMissing)
                    CatalogRow(
                      busy: picker.downloading,
                      error: picker.downloadError == null
                          ? null
                          : assistantNetworkErrorText(
                              picker.downloadError!,
                              context.l10n,
                            ),
                      onDownload: picker.download,
                    ),
                  if (groups.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        l10n.assistant.modelProviderNoModelMatch,
                        style: type.bodySmall.textMuted,
                      ),
                    ),
                  for (final g in groups) ...[
                    ProviderHeader(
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
                  widget.pinned
                      ? l10n.assistant.localOnly
                      : widget.localOnly
                      ? l10n.assistant.localModels
                      : picker.catalogUpdatedAt > 0
                      ? l10n.assistant.modelCatalogUpdatedAt(
                          time: formatEditorDateTime(
                            context,
                            DateTime.fromMillisecondsSinceEpoch(
                              picker.catalogUpdatedAt,
                            ),
                          ),
                        )
                      : l10n.assistant.llmPickerDataSource,
                  style: type.labelSmall.textMuted,
                  maxLines: widget.pinned ? 3 : 1,
                  overflow: .ellipsis,
                ),
              ),
              MButton(
                label:
                    '${widget.localOnly ? l10n.assistant.localModels : l10n.assistant.modelProviderManage} →',
                variant: .link,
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
