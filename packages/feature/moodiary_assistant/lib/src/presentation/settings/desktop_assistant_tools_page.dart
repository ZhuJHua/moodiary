import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/presentation/widget/assistant_tool_ui.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

class DesktopAssistantToolsPage extends StatelessWidget {
  const DesktopAssistantToolsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final groups = <String, List<AssistantTool>>{};
    for (final tool in AssistantTool.values) {
      final section = switch (tool) {
        .listCategories ||
        .createCategory ||
        .updateCategory ||
        .deleteCategory => context.l10n.common.category,
        .recallMemory ||
        .rememberFact ||
        .forgetFact => context.l10n.assistant.memoryTitle,
        .searchDiaries ||
        .getDiary ||
        .getStats ||
        .getDiaryLinks ||
        .listTags ||
        .createDiary ||
        .updateDiary ||
        .deleteDiary => context.l10n.diary.diaries,
      };
      (groups[section] ??= []).add(tool);
    }
    return DesktopSettingsPage(
      title: context.l10n.assistant.builtInTools,
      parents: [context.l10n.app.servicesAssistant],
      slivers: [
        for (final group in groups.entries)
          MSliverSettingGroup(
            first: group.key == groups.keys.first,
            title: group.key,
            showLeadingIcons: true,
            dividerIndent: MListTile.leadingTextInsetOf(context),
            children: [for (final tool in group.value) _tool(context, tool)],
          ),
      ],
    );
  }

  Widget _tool(BuildContext context, AssistantTool tool) {
    final display = assistantToolDisplay(context, tool);
    return MListTile(
      leading: Icon(display.icon, size: 16),
      title: display.title,
      subtitle: display.description,
    );
  }
}
