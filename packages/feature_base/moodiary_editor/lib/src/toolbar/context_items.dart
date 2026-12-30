import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import 'editor_command.dart';
import 'editor_state.dart';
import 'mobile_toolbar_button.dart';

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
  final t = context.l10n.editor.toolbar;
  Widget button(
    IconData icon,
    String tooltip,
    VoidCallback? onTap, {
    bool pressed = false,
  }) => MobileToolIcon(
    key: ValueKey(tooltip),
    icon: icon,
    label: tooltip,
    selected: pressed,
    minWidth: 36,
    onTap: onTap,
  );
  Widget width() => button(
    LucideIcons.moveHorizontal,
    t.width,
    () => onTogglePopover(.width),
    pressed: popover == .width,
  );
  final moveAndDelete = [
    button(LucideIcons.arrowUp, t.moveUp, () => exec(.moveBlockUp)),
    button(LucideIcons.arrowDown, t.moveDown, () => exec(.moveBlockDown)),
    button(LucideIcons.trash2, t.delete, () => exec(.deleteBlock)),
  ];
  Widget chip(List<Widget> children) => Container(
    height: 40,
    constraints: const BoxConstraints(maxWidth: 160),
    padding: const .symmetric(horizontal: 12),
    child: Row(mainAxisSize: .min, spacing: 6, children: children),
  );
  Widget text(String label) =>
      Flexible(child: Text(label, maxLines: 1, overflow: .ellipsis));
  Widget nameChip(IconData icon, String placeholder) {
    final name = (s.node?.attrs['name'] as String?)?.trim() ?? '';
    final label = name.isEmpty ? placeholder : name;
    return MobileToolbarButton(
      label: label,
      tooltip: t.rename,
      surface: .group,
      textRole: context.theme.typography.labelLarge,
      onTap: onRenameMedia,
      child: chip([Icon(icon, size: 16), text(label)]),
    );
  }

  const none = (kind: ToolbarContextKind.none, items: <Widget>[]);
  if (s.textSelected && !s.inCodeBlock) {
    return (kind: .text, items: const []);
  }
  final block = switch (s.nodeType) {
    .image => [
      nameChip(LucideIcons.image, t.image),
      button(LucideIcons.maximize2, t.view, () => exec(.previewImage)),
      width(),
      ...moveAndDelete,
    ],
    .video => [nameChip(LucideIcons.video, t.video), width(), ...moveAndDelete],
    .audio => [nameChip(LucideIcons.music, t.audio), ...moveAndDelete],
    .attachment => [
      nameChip(LucideIcons.paperclip, t.attachment),
      button(LucideIcons.externalLink, t.open, () => exec(.openAttachment)),
      ...moveAndDelete,
    ],
    .horizontalRule => [
      MobileToolbarButton(
        label: t.style,
        surface: .group,
        textRole: context.theme.typography.labelLarge,
        selected: popover == .divider,
        onTap: () => onTogglePopover(.divider),
        child: chip([
          text(t.style),
          const Icon(LucideIcons.chevronDown, size: 16),
        ]),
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
          t.tableAddRow,
          () => exec(.tableAddRowAfter),
        ),
        button(
          LucideIcons.listX,
          t.tableDeleteRow,
          () => exec(.tableDeleteRow),
        ),
        button(
          LucideIcons.betweenVerticalEnd,
          t.tableAddColumn,
          () => exec(.tableAddColumnAfter),
        ),
        button(
          LucideIcons.squareMinus,
          t.tableDeleteColumn,
          () => exec(.tableDeleteColumn),
        ),
        button(
          LucideIcons.tableProperties,
          t.tableMenu,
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
          t.outdent,
          s.canOutdent ? () => exec(.outdent) : null,
        ),
        button(
          LucideIcons.listIndentIncrease,
          t.indent,
          s.canIndent ? () => exec(.indent) : null,
        ),
      ],
    );
  }
  if (s.inCodeBlock) {
    return (
      kind: .code,
      items: [
        button(LucideIcons.copy, t.copyCode, () => exec(.copyCode)),
        button(LucideIcons.arrowDownToLine, t.exitCode, () => exec(.exitCode)),
      ],
    );
  }
  return none;
}
