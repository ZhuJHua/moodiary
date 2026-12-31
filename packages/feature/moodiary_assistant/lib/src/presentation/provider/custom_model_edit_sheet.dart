import 'package:flutter/services.dart';
import 'package:moodiary_assistant/src/application/context_window_usage.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

const int _kCustomLimitValue = 0;

const List<int> customModelContextPresets = [
  16000,
  32000,
  64000,
  128000,
  200000,
  256000,
  1000000,
];

const List<int> customModelOutputPresets = [4096, 8192, 16384, 32768, 65536];

String customModelSubtitle(Translations l10n, CustomLlmModel model) {
  return [
    '${formatContextTokens(model.contextLimit)} / '
        '${formatContextTokens(model.outputLimit)}',
    if (model.toolCall) l10n.assistant.tool,
    if (model.reasoning) l10n.assistant.modelProviderBadgeReasoning,
    if (model.attachment) l10n.assistant.modelProviderBadgeVision,
  ].join(' · ');
}

Future<CustomLlmModel?> showCustomModelEditSheet(
  BuildContext context, {
  CustomLlmModel? initial,
  CustomLlmModel? Function(String id)? lookupPreset,
}) => MSheet.show<CustomLlmModel>(
  context,
  width: 460,
  builder: (_) =>
      CustomModelEditSheet(initial: initial, lookupPreset: lookupPreset),
);

class CustomModelEditSheet extends StatefulWidget {
  const CustomModelEditSheet({super.key, this.initial, this.lookupPreset});

  final CustomLlmModel? initial;
  final CustomLlmModel? Function(String id)? lookupPreset;

  @override
  State<CustomModelEditSheet> createState() => _CustomModelEditSheetState();
}

class _CustomModelEditSheetState extends State<CustomModelEditSheet> {
  late final _id = TextEditingController(text: widget.initial?.id ?? '');
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  final _contextInput = TextEditingController();
  final _outputInput = TextEditingController();

  late int _contextSelect;
  late int _outputSelect;
  late bool _toolCall;
  late bool _reasoning;
  late bool _attachment;
  late bool _userTouchedConfig = widget.initial != null;

  @override
  void initState() {
    super.initState();
    _apply(widget.initial ?? const CustomLlmModel(id: ''));
  }

  void _apply(CustomLlmModel model) {
    _contextInput.text = '${model.contextLimit}';
    _contextSelect = customModelContextPresets.contains(model.contextLimit)
        ? model.contextLimit
        : _kCustomLimitValue;
    _outputInput.text = '${model.outputLimit}';
    _outputSelect = customModelOutputPresets.contains(model.outputLimit)
        ? model.outputLimit
        : _kCustomLimitValue;
    _toolCall = model.toolCall;
    _reasoning = model.reasoning;
    _attachment = model.attachment;
  }

  @override
  void dispose() {
    _id.dispose();
    _name.dispose();
    _contextInput.dispose();
    _outputInput.dispose();
    super.dispose();
  }

  int get _resolvedContextLimit => _contextSelect == _kCustomLimitValue
      ? (int.tryParse(_contextInput.text.trim()) ?? 0)
      : _contextSelect;

  int get _resolvedOutputLimit => _outputSelect == _kCustomLimitValue
      ? (int.tryParse(_outputInput.text.trim()) ?? 0)
      : _outputSelect;

  bool get _outputExceedsContext =>
      _resolvedContextLimit > 0 &&
      _resolvedOutputLimit > 0 &&
      _resolvedOutputLimit > _resolvedContextLimit;

  bool get _canSave =>
      _id.text.trim().isNotEmpty &&
      _resolvedContextLimit > 0 &&
      _resolvedOutputLimit > 0 &&
      !_outputExceedsContext;

  void _onIdChanged(String value) {
    if (!_userTouchedConfig && widget.lookupPreset != null) {
      _apply(widget.lookupPreset!(value) ?? CustomLlmModel(id: value.trim()));
    }
    setState(() {});
  }

  void _submit() {
    if (!_canSave) return;
    Navigator.of(context).pop(
      CustomLlmModel(
        id: _id.text.trim(),
        name: _name.text.trim(),
        contextLimit: _resolvedContextLimit,
        outputLimit: _resolvedOutputLimit,
        toolCall: _toolCall,
        reasoning: _reasoning,
        attachment: _attachment,
      ),
    );
  }

  Widget _limitSubgroup({
    required Translations l10n,
    required String title,
    required List<int> presets,
    required int selected,
    required int defaultValue,
    required TextEditingController controller,
    required ValueChanged<int> onSelect,
    String? errorText,
  }) {
    final isCustom = selected == _kCustomLimitValue;
    return MListSubgroup(
      parent: MListTile.select<int>(
        title: title,
        value: selected,
        options: [
          for (final v in presets)
            MSelectOption(value: v, label: formatContextTokens(v)),
          MSelectOption(value: _kCustomLimitValue, label: l10n.common.custom),
        ],
        onChanged: (v) => setState(() {
          _userTouchedConfig = true;
          onSelect(v);
          if (v != _kCustomLimitValue) controller.text = '$v';
        }),
      ),
      children: [
        if (isCustom)
          Padding(
            padding: const .fromLTRB(16, 4, 16, 12),
            child: MField(
              controller: controller,
              hintText: '$defaultValue',
              suffixText: 'tokens',
              errorText: errorText,
              keyboardType: .number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              showClear: false,
              onChanged: (_) => setState(() => _userTouchedConfig = true),
              onSubmitted: (_) => _submit(),
            ),
          )
        else if (errorText != null)
          Padding(
            padding: const .fromLTRB(16, 0, 16, 10),
            child: Text(
              errorText,
              style: context.theme.typography.labelSmall.dangerText,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final contextError =
        _contextSelect == _kCustomLimitValue && _resolvedContextLimit <= 0
        ? l10n.assistant.customModelLimitInvalid
        : null;
    final outputError =
        _outputSelect == _kCustomLimitValue && _resolvedOutputLimit <= 0
        ? l10n.assistant.customModelLimitInvalid
        : _outputExceedsContext
        ? l10n.assistant.customModelOutputExceedsContext
        : null;

    return MSheetScaffold<CustomLlmModel>(
      title: widget.initial == null
          ? l10n.assistant.customModelAdd
          : l10n.assistant.customModelEdit,
      showCloseButton: true,
      actions: [
        MAction(label: l10n.common.cancel, role: .cancel),
        MAction(
          label: l10n.common.save,
          role: .confirm,
          isPrimary: true,
          enabled: _canSave,
          onPressed: _submit,
        ),
      ],
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: 14,
        children: [
          MField(
            controller: _id,
            label: l10n.assistant.customModelId,
            hintText: 'gpt-4o',
            autofocus: widget.initial == null,
            showClear: false,
            textInputAction: .next,
            onChanged: _onIdChanged,
            onSubmitted: (_) => _submit(),
          ),
          MField(
            controller: _name,
            label: l10n.assistant.customModelDisplayName,
            hintText: l10n.assistant.customModelDisplayNameHint,
            showClear: false,
            onSubmitted: (_) => _submit(),
          ),
          MListGroup(
            children: [
              _limitSubgroup(
                l10n: l10n,
                title: l10n.assistant.customModelContextLimit,
                presets: customModelContextPresets,
                selected: _contextSelect,
                defaultValue: CustomLlmModel.defaultContextLimit,
                controller: _contextInput,
                onSelect: (v) => _contextSelect = v,
                errorText: contextError,
              ),
              _limitSubgroup(
                l10n: l10n,
                title: l10n.assistant.customModelOutputLimit,
                presets: customModelOutputPresets,
                selected: _outputSelect,
                defaultValue: CustomLlmModel.defaultOutputLimit,
                controller: _outputInput,
                onSelect: (v) => _outputSelect = v,
                errorText: outputError,
              ),
            ],
          ),
          MListGroup(
            children: [
              MListTile.switchTile(
                leading: const Icon(LucideIcons.wrench),
                title: l10n.assistant.tool,
                value: _toolCall,
                onChanged: (v) => setState(() {
                  _userTouchedConfig = true;
                  _toolCall = v;
                }),
              ),
              MListTile.switchTile(
                leading: const Icon(LucideIcons.brain),
                title: l10n.assistant.modelProviderBadgeReasoning,
                value: _reasoning,
                onChanged: (v) => setState(() {
                  _userTouchedConfig = true;
                  _reasoning = v;
                }),
              ),
              MListTile.switchTile(
                leading: const Icon(LucideIcons.image),
                title: l10n.assistant.modelProviderBadgeVision,
                value: _attachment,
                onChanged: (v) => setState(() {
                  _userTouchedConfig = true;
                  _attachment = v;
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
