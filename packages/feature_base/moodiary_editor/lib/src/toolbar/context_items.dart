import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import 'editor_state.dart';
import 'panel_parts.dart';
import 'toolbar_button.dart';

enum ToolbarPopover { width, divider, table }

enum ToolbarContextKind {
  none,
  text,
  block,
  table,
  list,
  code;

  bool get replacesTools => this == .text || this == .block;
}

typedef ToolbarContext = ({ToolbarContextKind kind, List<Widget> items});

ToolbarContext buildToolbarContext(
  BuildContext context, {
  required EditorState state,
  required EditorExec exec,
  required ToolbarPopover? popover,
  required ValueChanged<ToolbarPopover> onTogglePopover,
  required VoidCallback onRenameMedia,
}) {
  final s = state;
  final l10n = context.l10n;
  Widget button(
    IconData icon,
    String tooltip,
    VoidCallback? onTap, {
    bool pressed = false,
  }) => ToolbarIconButton(
    key: ValueKey(tooltip),
    icon: icon,
    tooltip: tooltip,
    tone: pressed ? .on : .plain,
    onTap: onTap,
  );
  Widget width() => button(
    LucideIcons.moveHorizontal,
    l10n.editor.toolbar.width,
    () => onTogglePopover(.width),
    pressed: popover == .width,
  );
  final moveAndDelete = [
    button(
      LucideIcons.arrowUp,
      l10n.editor.toolbar.moveUp,
      () => exec(.moveBlockUp),
    ),
    button(
      LucideIcons.arrowDown,
      l10n.editor.toolbar.moveDown,
      () => exec(.moveBlockDown),
    ),
    button(
      LucideIcons.trash2,
      l10n.editor.toolbar.delete,
      () => exec(.deleteBlock),
    ),
  ];
  Widget nameChip(IconData icon, String placeholder) => ToolbarNameChip(
    icon: icon,
    name: s.node?.attrs['name'] as String?,
    placeholder: placeholder,
    tooltip: l10n.editor.toolbar.rename,
    onTap: onRenameMedia,
  );
  const none = (kind: ToolbarContextKind.none, items: <Widget>[]);
  if (s.textSelected && !s.inCodeBlock) {
    return (kind: .text, items: const []);
  }
  final block = switch (s.nodeType) {
    .image => [
      nameChip(LucideIcons.image, l10n.editor.toolbar.image),
      button(
        LucideIcons.maximize2,
        l10n.editor.toolbar.view,
        () => exec(.previewImage),
      ),
      width(),
      ...moveAndDelete,
    ],
    .video => [
      nameChip(LucideIcons.video, l10n.editor.toolbar.video),
      width(),
      ...moveAndDelete,
    ],
    .audio => [
      nameChip(LucideIcons.music, l10n.editor.toolbar.audio),
      ...moveAndDelete,
    ],
    .attachment => [
      nameChip(LucideIcons.paperclip, l10n.editor.toolbar.attachment),
      button(
        LucideIcons.externalLink,
        l10n.editor.toolbar.open,
        () => exec(.openAttachment),
      ),
      ...moveAndDelete,
    ],
    .horizontalRule => [
      ToolbarLabelButton(
        icon: LucideIcons.chevronDown,
        label: l10n.editor.toolbar.style,
        pressed: popover == .divider,
        onTap: () => onTogglePopover(.divider),
      ),
      ...moveAndDelete,
    ],
    null => null,
  };
  if (block != null) return (kind: .block, items: block);
  if (s.link != null) return none;
  if (s.inTable) {
    return (
      kind: .table,
      items: [
        button(
          LucideIcons.betweenHorizontalEnd,
          l10n.editor.toolbar.tableAddRow,
          () => exec(.tableAddRowAfter),
        ),
        button(
          LucideIcons.listX,
          l10n.editor.toolbar.tableDeleteRow,
          () => exec(.tableDeleteRow),
        ),
        button(
          LucideIcons.betweenVerticalEnd,
          l10n.editor.toolbar.tableAddColumn,
          () => exec(.tableAddColumnAfter),
        ),
        button(
          LucideIcons.squareMinus,
          l10n.editor.toolbar.tableDeleteColumn,
          () => exec(.tableDeleteColumn),
        ),
        button(
          LucideIcons.tableProperties,
          l10n.editor.toolbar.tableMenu,
          () => onTogglePopover(.table),
          pressed: popover == .table,
        ),
      ],
    );
  }
  if (s.list != null) {
    return (
      kind: .list,
      items: [
        button(
          LucideIcons.listIndentDecrease,
          l10n.editor.toolbar.outdent,
          s.canOutdent ? () => exec(.outdent) : null,
        ),
        button(
          LucideIcons.listIndentIncrease,
          l10n.editor.toolbar.indent,
          s.canIndent ? () => exec(.indent) : null,
        ),
      ],
    );
  }
  if (s.inCodeBlock) {
    return (
      kind: .code,
      items: [
        button(
          LucideIcons.copy,
          l10n.editor.toolbar.copyCode,
          () => exec(.copyCode),
        ),
        button(
          LucideIcons.arrowDownToLine,
          l10n.editor.toolbar.exitCode,
          () => exec(.exitCode),
        ),
      ],
    );
  }
  return none;
}
