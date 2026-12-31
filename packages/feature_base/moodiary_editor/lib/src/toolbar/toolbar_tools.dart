import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import 'editor_command.dart';
import 'insert_item.dart';

enum ToolbarTool {
  insert(LucideIcons.plus, shownByDefault: true),
  format(LucideIcons.type, shownByDefault: true),
  task(
    LucideIcons.listTodo,
    command: EditorCommand.toggleTaskList,
    shownByDefault: true,
  ),
  image(LucideIcons.image, media: InsertItem.gallery, shownByDefault: true),
  link(LucideIcons.link, shownByDefault: true),
  diaryLink(
    LucideIcons.bookOpen,
    command: EditorCommand.insertDiaryLink,
    shownByDefault: true,
  ),
  bold(LucideIcons.bold, command: EditorCommand.toggleBold),
  italic(LucideIcons.italic, command: EditorCommand.toggleItalic),
  underline(LucideIcons.underline, command: EditorCommand.toggleUnderline),
  strike(LucideIcons.strikethrough, command: EditorCommand.toggleStrike),
  highlight(LucideIcons.highlighter, command: EditorCommand.toggleHighlight),
  inlineCode(LucideIcons.code, command: EditorCommand.toggleCode),
  bulletList(LucideIcons.list, command: EditorCommand.toggleBulletList),
  orderedList(
    LucideIcons.listOrdered,
    command: EditorCommand.toggleOrderedList,
  ),
  quote(LucideIcons.textQuote, command: EditorCommand.toggleBlockquote),
  codeBlock(LucideIcons.squareCode, command: EditorCommand.toggleCodeBlock),
  table(LucideIcons.table, command: EditorCommand.insertTable),
  divider(
    LucideIcons.separatorHorizontal,
    command: EditorCommand.insertHorizontalRule,
  ),
  camera(LucideIcons.camera, media: InsertItem.camera),
  video(LucideIcons.video, media: InsertItem.video),
  record(LucideIcons.mic, media: InsertItem.record),
  audio(LucideIcons.fileAudio, media: InsertItem.audio),
  attachment(LucideIcons.paperclip, media: InsertItem.attachment),
  clearFormat(
    LucideIcons.removeFormatting,
    command: EditorCommand.clearFormatting,
  );

  final IconData icon;
  final bool shownByDefault;

  final EditorCommand? command;
  final InsertItem? media;

  const ToolbarTool(
    this.icon, {
    this.shownByDefault = false,
    this.command,
    this.media,
  });

  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      insert => l10n.editor.toolbar.insert,
      format => l10n.editor.toolbar.format,
      task => l10n.editor.toolbar.task,
      image => l10n.editor.toolbar.image,
      link => l10n.editor.toolbar.link,
      diaryLink => l10n.editor.toolbar.diaryLink,
      bold => l10n.editor.toolbar.bold,
      italic => l10n.editor.toolbar.italic,
      underline => l10n.editor.toolbar.underline,
      strike => l10n.editor.toolbar.strike,
      highlight => l10n.editor.toolbar.highlight,
      inlineCode => l10n.editor.toolbar.inlineCode,
      bulletList => l10n.editor.toolbar.bulletList,
      orderedList => l10n.editor.toolbar.orderedList,
      quote => l10n.editor.toolbar.quote,
      codeBlock => l10n.editor.toolbar.codeBlock,
      table => l10n.editor.toolbar.table,
      divider => l10n.editor.toolbar.divider,
      camera => l10n.editor.toolbar.camera,
      video => l10n.editor.toolbar.video,
      record => l10n.editor.toolbar.record,
      audio => l10n.editor.toolbar.audio,
      attachment => l10n.editor.toolbar.attachment,
      clearFormat => l10n.editor.toolbar.clearFormat,
    };
  }

  static const selection = [
    bold,
    italic,
    underline,
    strike,
    highlight,
    link,
    format,
  ];

  static final defaults = [
    for (final tool in values)
      if (tool.shownByDefault) tool,
  ];
}

abstract final class ToolbarPrefs {
  static List<ToolbarTool> load() => resolveToolbar(
    MoodiaryKVs.editorToolbarOrder.get(),
    {...?MoodiaryKVs.editorToolbarHidden.get()},
  );

  static void save(List<ToolbarTool> shown) {
    MoodiaryKVs.editorToolbarOrder.set([for (final t in shown) t.name]);
    MoodiaryKVs.editorToolbarHidden.set([
      for (final t in ToolbarTool.defaults)
        if (!shown.contains(t)) t.name,
    ]);
  }

  static void reset() {
    MoodiaryKVs.editorToolbarOrder.remove();
    MoodiaryKVs.editorToolbarHidden.remove();
  }
}

@visibleForTesting
List<ToolbarTool> resolveToolbar(List<String>? saved, Set<String> hidden) {
  if (saved == null) return ToolbarTool.defaults;
  final byName = ToolbarTool.values.asNameMap();
  final merged = mergeOrder(
    [for (final t in ToolbarTool.defaults) t.name],
    saved.where(byName.containsKey).toList(),
    skip: hidden,
  );
  return [for (final name in merged) byName[name]!];
}

@visibleForTesting
List<String> mergeOrder(
  List<String> defaults,
  List<String> saved, {
  Set<String> skip = const {},
}) {
  final result = [...saved];
  for (var i = 0; i < defaults.length; i++) {
    final id = defaults[i];
    if (result.contains(id) || skip.contains(id)) continue;
    var at = 0;
    for (var j = i - 1; j >= 0; j--) {
      final prev = result.indexOf(defaults[j]);
      if (prev >= 0) {
        at = prev + 1;
        break;
      }
    }
    result.insert(at, id);
  }
  return result;
}
