import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

enum DesktopToolbarGroup {
  text,
  blocks,
  insert;

  String label(BuildContext context) {
    return switch (this) {
      .text => context.l10n.editor.toolbarGroupText,
      .blocks => context.l10n.editor.toolbarGroupBlocks,
      .insert => context.l10n.editor.toolbarGroupInsert,
    };
  }
}

abstract final class DesktopToolbarPrefs {
  static final defaults = List<ToolbarTool>.unmodifiable(
    decode(MoodiaryKVs.desktopEditorToolbar.defaultValue!),
  );

  static const textTools = [
    ToolbarTool.bold,
    ToolbarTool.italic,
    ToolbarTool.underline,
    ToolbarTool.strike,
    ToolbarTool.highlight,
    ToolbarTool.inlineCode,
    ToolbarTool.link,
    ToolbarTool.clearFormat,
  ];

  static const blockTools = [
    ToolbarTool.bulletList,
    ToolbarTool.orderedList,
    ToolbarTool.task,
    ToolbarTool.quote,
    ToolbarTool.codeBlock,
    ToolbarTool.divider,
  ];

  static const insertTools = [
    ToolbarTool.image,
    ToolbarTool.diaryLink,
    ToolbarTool.table,
    ToolbarTool.record,
    ToolbarTool.video,
    ToolbarTool.audio,
    ToolbarTool.attachment,
  ];

  static const allTools = [...textTools, ...blockTools, ...insertTools];

  static List<ToolbarTool> toolsOf(DesktopToolbarGroup group) =>
      switch (group) {
        .text => textTools,
        .blocks => blockTools,
        .insert => insertTools,
      };

  static DesktopToolbarGroup groupOf(ToolbarTool tool) {
    if (textTools.contains(tool)) return .text;
    if (blockTools.contains(tool)) return .blocks;
    return .insert;
  }

  static final Map<String, ToolbarTool> _byName = {
    for (final tool in allTools) tool.name: tool,
  };

  static List<ToolbarTool> decode(List<String> names) {
    final seen = <ToolbarTool>{};
    final result = <ToolbarTool>[];
    for (final name in names) {
      final tool = _byName[name];
      if (tool != null && seen.add(tool)) result.add(tool);
    }
    return result;
  }

  @visibleForTesting
  static List<ToolbarTool> load() =>
      decode(MoodiaryKVs.desktopEditorToolbar.get()!);

  static void save(List<ToolbarTool> shown) {
    MoodiaryKVs.desktopEditorToolbar.set([for (final tool in shown) tool.name]);
  }

  static void reset() {
    MoodiaryKVs.desktopEditorToolbar.remove();
  }

  static bool isDefault(List<ToolbarTool> shown) => listEquals(shown, defaults);
}

class DesktopToolbarGlyph extends StatelessWidget {
  const DesktopToolbarGlyph({
    super.key,
    required this.tool,
    this.color,
    this.iconSize,
  });

  final ToolbarTool tool;
  final Color? color;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final typography = theme.typography;
    final fg = color ?? IconTheme.of(context).color ?? theme.colors.textMuted;
    return switch (tool) {
      .bold => Text(
        'B',
        style: typography.bodySmall.emphasized
            .withColor(fg)
            .copyWith(height: 1),
      ),
      .italic => Text(
        'I',
        style: typography.bodySmall
            .withColor(fg)
            .copyWith(height: 1, fontStyle: FontStyle.italic),
      ),
      .underline => Text(
        'U',
        style: typography.bodySmall
            .withColor(fg)
            .copyWith(height: 1, decoration: TextDecoration.underline),
      ),
      .strike => Text(
        'S',
        style: typography.bodySmall
            .withColor(fg)
            .copyWith(height: 1, decoration: TextDecoration.lineThrough),
      ),
      _ => Icon(tool.icon, size: iconSize, color: color),
    };
  }
}
