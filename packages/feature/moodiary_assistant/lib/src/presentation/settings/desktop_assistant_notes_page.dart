import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import '../widget/desktop_assistant_form.dart';

class DesktopAssistantNotesPage extends ConsumerStatefulWidget {
  const DesktopAssistantNotesPage({super.key});
  @override
  ConsumerState<DesktopAssistantNotesPage> createState() =>
      _DesktopAssistantNotesPageState();
}

class _DesktopAssistantNotesPageState
    extends ConsumerState<DesktopAssistantNotesPage> {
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

  late final _initial = _text.text;
  @override
  Widget build(BuildContext context) {
    final muted = context.theme.typography.bodySmall.textMuted;
    final changed = _initial != _text.text;
    return DesktopAssistantForm(
      showHint: true,
      save: changed ? _save : null,
      child: (footer) => DesktopSettingsPage(
        title: context.l10n.assistant.notesTitle,
        parents: [context.l10n.app.servicesAssistant],
        footer: footer,
        slivers: [
          SliverLayoutBuilder(
            builder: (context, constraints) => SliverToBoxAdapter(
              child: Padding(
                padding: const .symmetric(horizontal: 8),
                child: Column(
                  crossAxisAlignment: .stretch,
                  spacing: 12,
                  children: [
                    SizedBox(
                      height: (constraints.viewportMainAxisExtent - 84).clamp(
                        180.0,
                        double.infinity,
                      ),
                      child: Column(
                        spacing: 6,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.l10n.assistant.notesFieldLabel,
                                  style: muted,
                                ),
                              ),
                              Text(
                                '${_text.text.characters.length} / $assistantUserNotesMaxChars',
                                style: muted.tabular,
                              ),
                            ],
                          ),
                          Expanded(
                            child: Semantics(
                              label: context.l10n.assistant.notesFieldLabel,
                              child: MField(
                                controller: _text,
                                maxLines: null,
                                expands: true,
                                maxLength: assistantUserNotesMaxChars,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(context.l10n.assistant.notesPrivacy, style: muted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
