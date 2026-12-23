import 'package:moodiary_assistant/src/application/model_picker_controller.dart';
import 'package:moodiary_assistant/src/data/model_resolver.dart';
import 'package:moodiary_assistant/src/presentation/model/mobile_model_tile.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

Future<String?> showMobileModelPicker(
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typography = context.theme.typography;
    final visible = filterModels(widget.options, _query);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .62,
      ),
      child: MSheetScaffold<String>(
        title: l10n.assistant.modelProviderPickModel,
        showCloseButton: true,
        subtitle: widget.providerName,
        icon: LucideIcons.cpu,
        actions: [MAction(label: l10n.common.cancel, role: .cancel)],
        slivers: [
          if (widget.options.length > 6)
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
                  MobileModelTile(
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
