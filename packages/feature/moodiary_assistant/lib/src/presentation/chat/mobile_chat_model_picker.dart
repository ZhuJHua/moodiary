import 'package:moodiary_assistant/src/application/model_picker_controller.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/presentation/model/mobile_model_tile.dart';
import 'package:moodiary_assistant/src/presentation/model/model_picker_widgets.dart';
import 'package:moodiary_assistant/src/presentation/provider/catalog_error.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

Future<GlobalModelChoice?> showMobileChatModelPicker(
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
  State<_GlobalModelPickerBody> createState() => _GlobalModelPickerBodyState();
}

class _GlobalModelPickerBodyState extends State<_GlobalModelPickerBody> {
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

  void _leave(VoidCallback then) {
    Navigator.of(context).pop();
    then();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typography = context.theme.typography;
    final groups = picker.visibleGroups(widget.providerId, widget.modelId);
    final levels =
        picker.optionOf(picker.providerId, picker.modelId)?.levels ??
        const <String>[];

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
            value: picker.choice,
          ),
        ],
        slivers: [
          if (picker.totalOptions > 6)
            SliverToBoxAdapter(
              child: Padding(
                padding: const .only(bottom: 8),
                child: MField(
                  controller: _search,
                  hintText: l10n.assistant.modelProviderSearchModelHint,
                  onChanged: picker.search,
                ),
              ),
            ),
          if (picker.catalogMissing)
            SliverToBoxAdapter(
              child: CatalogRow(
                busy: picker.downloading,
                error: picker.downloadError == null
                    ? null
                    : assistantNetworkErrorText(
                        picker.downloadError!,
                        context.l10n,
                      ),
                onDownload: picker.download,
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
                child: ProviderHeader(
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
                      MobileModelTile(
                        key:
                            option.id == widget.modelId &&
                                group.provider.id == widget.providerId
                            ? _currentKey
                            : null,
                        option: option,
                        custom: group.provider.isPreset
                            ? null
                            : group.provider.customModel(option.id),
                        selected:
                            group.provider.id == picker.providerId &&
                            option.id == picker.modelId,
                        missing: option.id == missingId,
                        onTap: group.hasKey
                            ? () => picker.pick(group.provider, option)
                            : null,
                        below:
                            group.provider.id == picker.providerId &&
                                option.id == picker.modelId &&
                                levels.isNotEmpty
                            ? LevelChips(
                                levels: levels,
                                stored: picker.level,
                                onChanged: picker.pickLevel,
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
                      picker.catalogUpdatedAt > 0
                          ? l10n.assistant.modelCatalogUpdatedAt(
                              time: TimeFormat.listDateTime(
                                DateTime.fromMillisecondsSinceEpoch(
                                  picker.catalogUpdatedAt,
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
