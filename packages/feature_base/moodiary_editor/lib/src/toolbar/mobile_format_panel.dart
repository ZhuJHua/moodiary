import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import 'editor_command.dart';
import 'editor_state.dart';
import 'panel_parts.dart';

class MobileFormatPanel extends StatelessWidget {
  final EditorState state;
  final EditorExec exec;

  const MobileFormatPanel({super.key, required this.state, required this.exec});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typo = context.theme.typography;
    Widget heading(int level, double size) => MSegment(
      selected: state.block.headingLevel == level,
      onTap: () => exec(.setHeading, {'level': level}),
      semanticLabel: 'H$level',
      child: MSegmentText(
        'H$level',
        style: typo.titleMedium.emphasized.text.copyWith(fontSize: size),
      ),
    );
    Widget mark(
      EditorMark mark,
      IconData icon,
      String label,
      EditorCommand c,
    ) => MSegment(
      selected: state.has(mark),
      onTap: state.isMarkEnabled(mark) ? () => exec(c) : null,
      semanticLabel: label,
      child: Icon(icon, size: 20),
    );
    Widget list(
      EditorList list,
      IconData icon,
      String label,
      EditorCommand c,
    ) => MSegment(
      selected: state.list == list,
      onTap: () => exec(c),
      semanticLabel: label,
      child: _IconLabel(icon: icon, label: label, vertical: true),
    );
    return PanelScroll(
      top: 16,
      gap: 12,
      children: [
        MSegmentGroup(
          height: 48,
          children: [
            MSegment(
              selected: state.block == .paragraph,
              onTap: () => exec(.setParagraph),
              semanticLabel: l10n.editor.toolbar.paragraph,
              child: MSegmentText(
                l10n.editor.toolbar.paragraph,
                style: typo.labelLarge.text,
              ),
            ),
            heading(1, 19),
            heading(2, 17),
            heading(3, 15),
          ],
        ),
        SizedBox(
          height: 52,
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                flex: 4,
                child: MSegmentGroup(
                  children: [
                    mark(
                      .bold,
                      LucideIcons.bold,
                      l10n.editor.toolbar.bold,
                      .toggleBold,
                    ),
                    mark(
                      .italic,
                      LucideIcons.italic,
                      l10n.editor.toolbar.italic,
                      .toggleItalic,
                    ),
                    mark(
                      .underline,
                      LucideIcons.underline,
                      l10n.editor.toolbar.underline,
                      .toggleUnderline,
                    ),
                    mark(
                      .strike,
                      LucideIcons.strikethrough,
                      l10n.editor.toolbar.strike,
                      .toggleStrike,
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: MSegmentGroup(
                  children: [
                    mark(
                      .highlight,
                      LucideIcons.highlighter,
                      l10n.editor.toolbar.highlight,
                      .toggleHighlight,
                    ),
                    mark(
                      .code,
                      LucideIcons.code,
                      l10n.editor.toolbar.inlineCode,
                      .toggleCode,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 60,
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                flex: 3,
                child: MSegmentGroup(
                  children: [
                    list(
                      .bullet,
                      LucideIcons.list,
                      l10n.editor.toolbar.bulletList,
                      .toggleBulletList,
                    ),
                    list(
                      .ordered,
                      LucideIcons.listOrdered,
                      l10n.editor.toolbar.orderedList,
                      .toggleOrderedList,
                    ),
                    list(
                      .task,
                      LucideIcons.listTodo,
                      l10n.editor.toolbar.taskList,
                      .toggleTaskList,
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: MSegmentGroup(
                  children: [
                    MSegment(
                      onTap: state.canOutdent ? () => exec(.outdent) : null,
                      semanticLabel: l10n.editor.toolbar.outdent,
                      child: _IconLabel(
                        icon: LucideIcons.listIndentDecrease,
                        label: l10n.editor.toolbar.outdent,
                        vertical: true,
                      ),
                    ),
                    MSegment(
                      onTap: state.canIndent ? () => exec(.indent) : null,
                      semanticLabel: l10n.editor.toolbar.indent,
                      child: _IconLabel(
                        icon: LucideIcons.listIndentIncrease,
                        label: l10n.editor.toolbar.indent,
                        vertical: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 52,
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                flex: 2,
                child: MSegmentGroup(
                  children: [
                    MSegment(
                      selected: state.block == .blockquote,
                      onTap: () => exec(.toggleBlockquote),
                      semanticLabel: l10n.editor.toolbar.quote,
                      child: _IconLabel(
                        icon: LucideIcons.textQuote,
                        label: l10n.editor.toolbar.quote,
                      ),
                    ),
                    MSegment(
                      selected: state.block == .codeBlock,
                      onTap: () => exec(.toggleCodeBlock),
                      semanticLabel: l10n.editor.toolbar.codeBlock,
                      child: _IconLabel(
                        icon: LucideIcons.squareCode,
                        label: l10n.editor.toolbar.codeBlock,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _PanelButton(
                  onTap: state.isToolEnabled(.clearFormat)
                      ? () => exec(.clearFormatting)
                      : null,
                  child: _IconLabel(
                    icon: LucideIcons.removeFormatting,
                    label: l10n.editor.toolbar.clearFormat,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PanelButton extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;

  const _PanelButton({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final foreground = onTap == null ? theme.disabledForeground : colors.text;
    final radius = BorderRadius.circular(theme.radii.md);
    return MInkWell(
      onTap: onTap,
      enabled: onTap != null,
      borderRadius: radius,
      child: Container(
        alignment: .center,
        decoration: MuiShape.decoration(
          color: colors.fill,
          borderRadius: radius,
        ),
        child: IconTheme.merge(
          data: IconThemeData(color: foreground),
          child: child,
        ),
      ),
    );
  }
}

class _IconLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool vertical;

  const _IconLabel({
    required this.icon,
    required this.label,
    this.vertical = false,
  });

  @override
  Widget build(BuildContext context) {
    final typo = context.theme.typography;
    final text = MSegmentText(
      label,
      style: vertical ? typo.labelSmall.text : typo.labelLarge.text,
    );
    return vertical
        ? Column(
            mainAxisAlignment: .center,
            spacing: 3,
            children: [Icon(icon, size: 20), text],
          )
        : Row(
            mainAxisAlignment: .center,
            mainAxisSize: .min,
            spacing: 6,
            children: [
              Icon(icon, size: 18),
              Flexible(child: text),
            ],
          );
  }
}
