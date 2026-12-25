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
  final a = l10n.assistant;
  return [
    '${formatContextTokens(model.contextLimit)} / '
        '${formatContextTokens(model.outputLimit)}',
    if (model.toolCall) a.tool,
    if (model.reasoning) a.modelProviderBadgeReasoning,
    if (model.attachment) a.modelProviderBadgeVision,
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
  late final _contextInput = TextEditingController(
    text:
        '${widget.initial?.contextLimit ?? CustomLlmModel.defaultContextLimit}',
  );
  late final _outputInput = TextEditingController(
    text: '${widget.initial?.outputLimit ?? CustomLlmModel.defaultOutputLimit}',
  );

  late int _contextSelect;
  late int _outputSelect;
  late bool _toolCall;
  late bool _reasoning;
  late bool _attachment;
  late bool _userTouchedConfig;

  @override
  void initState() {
    super.initState();
    final init = widget.initial;
    final ctx = init?.contextLimit ?? CustomLlmModel.defaultContextLimit;
    final out = init?.outputLimit ?? CustomLlmModel.defaultOutputLimit;
    _contextSelect = customModelContextPresets.contains(ctx)
        ? ctx
        : _kCustomLimitValue;
    _outputSelect = customModelOutputPresets.contains(out)
        ? out
        : _kCustomLimitValue;
    _toolCall = init?.toolCall ?? true;
    _reasoning = init?.reasoning ?? false;
    _attachment = init?.attachment ?? false;
    _userTouchedConfig = init != null;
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
      final model =
          widget.lookupPreset!(value) ?? CustomLlmModel(id: value.trim());
      _contextSelect = customModelContextPresets.contains(model.contextLimit)
          ? model.contextLimit
          : _kCustomLimitValue;
      _contextInput.text = '${model.contextLimit}';
      _outputSelect = customModelOutputPresets.contains(model.outputLimit)
          ? model.outputLimit
          : _kCustomLimitValue;
      _outputInput.text = '${model.outputLimit}';
      _toolCall = model.toolCall;
      _reasoning = model.reasoning;
      _attachment = model.attachment;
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
    required Translations t,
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
          MSelectOption(value: _kCustomLimitValue, label: t.common.custom),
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
    final t = context.l10n;
    final a = t.assistant;
    final contextError =
        _contextSelect == _kCustomLimitValue && _resolvedContextLimit <= 0
        ? a.customModelLimitInvalid
        : null;
    final outputError =
        _outputSelect == _kCustomLimitValue && _resolvedOutputLimit <= 0
        ? a.customModelLimitInvalid
        : _outputExceedsContext
        ? a.customModelOutputExceedsContext
        : null;

    return MSheetScaffold<CustomLlmModel>(
      title: widget.initial == null ? a.customModelAdd : a.customModelEdit,
      showCloseButton: true,
      actions: [
        MAction(label: t.common.cancel, role: .cancel),
        MAction(
          label: t.common.save,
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
            label: a.customModelId,
            hintText: 'gpt-4o',
            autofocus: widget.initial == null,
            showClear: false,
            textInputAction: .next,
            onChanged: _onIdChanged,
            onSubmitted: (_) => _submit(),
          ),
          MField(
            controller: _name,
            label: a.customModelDisplayName,
            hintText: a.customModelDisplayNameHint,
            showClear: false,
            onSubmitted: (_) => _submit(),
          ),
          MListGroup(
            children: [
              _limitSubgroup(
                t: t,
                title: a.customModelContextLimit,
                presets: customModelContextPresets,
                selected: _contextSelect,
                defaultValue: CustomLlmModel.defaultContextLimit,
                controller: _contextInput,
                onSelect: (v) => _contextSelect = v,
                errorText: contextError,
              ),
              _limitSubgroup(
                t: t,
                title: a.customModelOutputLimit,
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
                title: a.tool,
                value: _toolCall,
                onChanged: (v) => setState(() {
                  _userTouchedConfig = true;
                  _toolCall = v;
                }),
              ),
              MListTile.switchTile(
                leading: const Icon(LucideIcons.brain),
                title: a.modelProviderBadgeReasoning,
                value: _reasoning,
                onChanged: (v) => setState(() {
                  _userTouchedConfig = true;
                  _reasoning = v;
                }),
              ),
              MListTile.switchTile(
                leading: const Icon(LucideIcons.image),
                title: a.modelProviderBadgeVision,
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
