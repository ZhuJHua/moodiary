import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import '../editor/editor_widget.dart';
import 'editor_command.dart';
import 'editor_state.dart';
import 'mobile_panel.dart';
import 'mobile_toolbar_button.dart';
import 'toolbar_tools.dart';

class MobileFormatPanel extends StatelessWidget {
  final EditorState state;
  final EditorExec exec;

  const MobileFormatPanel({super.key, required this.state, required this.exec});

  @override
  Widget build(BuildContext context) {
    final large = MobilePanel.largeText(context);
    final t = context.l10n.editor.toolbar;
    final typography = context.theme.typography;
    Widget heading(int level, MuiTextRole role) {
      final label = level == 0 ? t.paragraph : 'H$level';
      return MobileToolbarButton(
        label: label,
        textRole: role.emphasized,
        selected: level == 0
            ? state.block == .paragraph
            : state.block.headingLevel == level,
        onTap: () => level == 0
            ? exec(.setParagraph)
            : exec(.setHeading, {'level': level}),
        child: Padding(
          padding: const .all(5),
          child: FittedBox(fit: .scaleDown, child: Text(label)),
        ),
      );
    }

    Widget mark(ToolbarTool tool) => MobileToolbarButton(
      label: tool.label(context),
      selected: state.isToolActive(tool),
      onTap: state.isToolEnabled(tool) ? () => exec(tool.command!) : null,
      child: Center(
        child: tool == .highlight
            ? Column(
                mainAxisSize: .min,
                spacing: 2,
                children: [
                  Icon(tool.icon),
                  Container(
                    width: 20,
                    height: 3,
                    decoration: BoxDecoration(
                      color: editorHighlightColor(
                        context.theme.colors.brightness,
                      ),
                      borderRadius: .circular(1.5),
                    ),
                  ),
                ],
              )
            : Icon(tool.icon),
      ),
    );
    Widget block(ToolbarTool tool) => MobilePanelAction(
      icon: tool.icon,
      label: tool == .task ? t.taskList : tool.label(context),
      selected: state.isToolActive(tool),
      onTap: () => exec(tool.command!),
    );
    final clear = MobilePanelAction(
      icon: LucideIcons.removeFormatting,
      label: t.clearFormat,
      onTap: state.isToolEnabled(.clearFormat)
          ? () => exec(.clearFormatting)
          : null,
    );
    return MobilePanel(
      rows: [
        MobilePanel.row(large ? 72 : 54, [
          heading(0, typography.labelLarge),
          heading(1, typography.titleLarge),
          heading(2, typography.titlePage),
          heading(3, typography.titleMedium),
        ]),
        MobilePanel.row(large ? 60 : 52, [
          mark(.bold),
          mark(.italic),
          mark(.underline),
          mark(.strike),
          mark(.highlight),
          mark(.inlineCode),
        ]),
        MobilePanel.row(large ? 84 : 62, [
          block(.bulletList),
          block(.orderedList),
          block(.task),
          if (!large) ...[block(.quote), block(.codeBlock), clear],
        ]),
        if (large)
          MobilePanel.row(84, [block(.quote), block(.codeBlock), clear]),
        MobilePanel.row(large ? 84 : 50, [
          MobilePanelAction(
            icon: LucideIcons.listIndentDecrease,
            label: t.outdent,
            horizontal: !large,
            onTap: state.canOutdent ? () => exec(.outdent) : null,
          ),
          MobilePanelAction(
            icon: LucideIcons.listIndentIncrease,
            label: t.indent,
            horizontal: !large,
            onTap: state.canIndent ? () => exec(.indent) : null,
          ),
        ]),
      ],
    );
  }
}
