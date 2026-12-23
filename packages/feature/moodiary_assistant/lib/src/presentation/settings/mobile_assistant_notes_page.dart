import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

class MobileAssistantNotesPage extends ConsumerStatefulWidget {
  const MobileAssistantNotesPage({super.key});

  @override
  ConsumerState<MobileAssistantNotesPage> createState() =>
      _MobileAssistantNotesPageState();
}

class _MobileAssistantNotesPageState
    extends ConsumerState<MobileAssistantNotesPage> {
  late final _text = TextEditingController(
    text: ref.read(assistantNotesProvider),
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    ref.read(assistantNotesProvider.notifier).save(_text.text);
    toast.success(message: context.l10n.assistant.notesSaved);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MScaffold(
      appBar: MAppBar(
        title: Text(l10n.assistant.notesTitle),
        actions: [
          MButton(variant: .plain, label: l10n.common.save, onPressed: _save),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const .fromLTRB(16, 0, 16, 32),
        children: [
          Text(
            l10n.assistant.notesLede,
            style: context.theme.typography.bodySmall.textMuted,
          ),
          const SizedBox(height: 12),
          MField(
            controller: _text,
            label: l10n.assistant.notesFieldLabel,
            maxLines: 12,
            maxLength: assistantUserNotesMaxChars,
          ),
        ],
      ),
    );
  }
}
