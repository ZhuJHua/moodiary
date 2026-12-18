part of 'assistant_notes_page.dart';

class DesktopAssistantNotesPage extends AssistantNotesPage {
  const DesktopAssistantNotesPage({super.key});
  @override
  State<AssistantNotesPage> createState() => _DesktopAssistantNotesPageState();
}

class _DesktopAssistantNotesPageState extends _AssistantNotesPageState {
  late final _initial = _text.text;
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final muted = context.theme.typography.bodySmall.textMuted;
    final changed = _initial != _text.text;
    return DesktopAssistantForm(
      showHint: true,
      save: changed ? _save : null,
      child: (footer) => DesktopSettingsPage(
        title: t.assistant.notesTitle,
        parents: [t.app.servicesAssistant],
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
                                  t.assistant.notesFieldLabel,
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
                              label: t.assistant.notesFieldLabel,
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
                    Text(t.desktop.notesPrivacy, style: muted),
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
