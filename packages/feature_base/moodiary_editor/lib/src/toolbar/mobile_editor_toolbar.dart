import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import 'context_items.dart';
import 'edge_fade_scroll.dart';
import 'toolbar_button.dart';
import 'toolbar_tools.dart';

class MobileEditorToolbar extends StatelessWidget {
  final ToolbarContextKind contextKind;
  final List<Widget> contextItems;
  final List<ToolbarTool> tools;
  final ToolbarButtonTone Function(ToolbarTool tool) toneOf;
  final bool Function(ToolbarTool tool) enabledOf;
  final ValueChanged<ToolbarTool> onTool;
  final bool keyboardShown;
  final VoidCallback onKeyboardToggle;

  const MobileEditorToolbar({
    super.key,
    this.contextKind = .none,
    this.contextItems = const [],
    required this.tools,
    required this.toneOf,
    required this.enabledOf,
    required this.onTool,
    required this.keyboardShown,
    required this.onKeyboardToggle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final l10n = context.l10n;
    final grouped = contextItems.isNotEmpty && !contextKind.replacesTools;
    final row = EdgeFadeScroll(
      key: ValueKey(contextKind),
      child: Row(
        spacing: 2,
        children: [
          if (grouped) ...[
            ToolbarContextGroup(children: contextItems),
            const ToolbarDivider(),
          ] else
            ...contextItems,
          for (final tool in tools)
            ToolbarIconButton(
              icon: tool.icon,
              tooltip: tool.label(context),
              tone: toneOf(tool),
              onTap: enabledOf(tool) ? () => onTool(tool) : null,
            ),
        ],
      ),
    );
    return ExcludeFocus(
      child: Container(
        height: 52,
        padding: const .symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: colors.background,
          border: Border(top: BorderSide(color: colors.divider, width: 1)),
        ),
        child: Row(
          children: [
            Expanded(child: row),
            if (tools.isNotEmpty || contextItems.isNotEmpty)
              const ToolbarDivider(),
            ToolbarIconButton(
              icon: keyboardShown
                  ? LucideIcons.chevronDown
                  : LucideIcons.keyboard,
              tooltip: keyboardShown
                  ? l10n.editor.toolbar.hideKeyboard
                  : l10n.editor.toolbar.showKeyboard,
              onTap: onKeyboardToggle,
            ),
          ],
        ),
      ),
    );
  }
}
