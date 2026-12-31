import 'package:moodiary_assistant/src/application/provider_edit_controller.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

class ProviderProtocolSelector extends StatelessWidget {
  const ProviderProtocolSelector({super.key, required this.editor});
  final ProviderEditController editor;

  Future<void> _select(BuildContext context, AssistantProviderType next) async {
    if (editor.type == next) return;
    if (editor.customModels.isNotEmpty) {
      final l10n = context.l10n;
      final confirmed = await MAlert.confirm(
        context,
        title: l10n.assistant.protocolSwitchTitle,
        message: l10n.assistant.protocolSwitchMessage,
        isDestructive: true,
      );
      if (!confirmed) return;
    }
    editor.changeProtocol(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String label(AssistantProviderType t) => switch (t) {
      .openaiCompletions => l10n.assistant.protocolOpenAiCompletions,
      .openaiResponses => l10n.assistant.protocolOpenAiResponses,
      .anthropicMessages => l10n.assistant.protocolAnthropicMessages,
    };
    return Column(
      crossAxisAlignment: .start,
      children: [
        MFormSection(
          l10n.assistant.protocolTitle,
          padding: const .only(bottom: 6),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in AssistantProviderType.values)
              MChip(
                label: label(t),
                selected: editor.type == t,
                onTap: () => _select(context, t),
              ),
          ],
        ),
      ],
    );
  }
}
