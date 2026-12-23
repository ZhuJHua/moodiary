import 'package:flutter/foundation.dart' show internal;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import 'panel_parts.dart';

enum InsertItem {
  gallery(LucideIcons.images, media: true),
  camera(LucideIcons.camera, media: true),
  video(LucideIcons.video, media: true),
  record(LucideIcons.mic, media: true),
  audio(LucideIcons.fileAudio, media: true),
  attachment(LucideIcons.paperclip, media: true),
  table(LucideIcons.table),
  divider(LucideIcons.separatorHorizontal),
  quote(LucideIcons.textQuote),
  codeBlock(LucideIcons.squareCode),
  task(LucideIcons.listTodo),
  diaryLink(LucideIcons.bookOpen);

  final IconData icon;
  final bool media;

  const InsertItem(this.icon, {this.media = false});

  String label(BuildContext context) {
    final t = context.l10n.editor.toolbar;
    return switch (this) {
      gallery => t.gallery,
      camera => t.camera,
      video => t.video,
      record => t.record,
      audio => t.audio,
      attachment => t.attachment,
      table => t.table,
      divider => t.divider,
      quote => t.quote,
      codeBlock => t.codeBlock,
      task => t.task,
      diaryLink => t.diaryLink,
    };
  }
}

@internal
class InsertPanel extends StatelessWidget {
  final bool inTable;
  final bool canTakePhoto;
  final ValueChanged<InsertItem> onInsert;

  const InsertPanel({
    super.key,
    required this.inTable,
    required this.canTakePhoto,
    required this.onInsert,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.l10n.editor.toolbar;
    final blocks = [
      for (final item in InsertItem.values)
        if (!item.media && !(inTable && item == .table)) item,
    ];
    return PanelScroll(
      top: 20,
      gap: 24,
      children: [
        _Section(
          title: t.mediaAndFiles,
          items: [
            for (final item in InsertItem.values)
              if (item.media && (item != .camera || canTakePhoto)) item,
          ],
          onInsert: onInsert,
        ),
        _Section(title: t.blocks, items: blocks, onInsert: onInsert),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<InsertItem> items;
  final ValueChanged<InsertItem> onInsert;

  const _Section({
    required this.title,
    required this.items,
    required this.onInsert,
  });

  @override
  Widget build(BuildContext context) {
    final typo = context.theme.typography;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        Padding(
          padding: const .only(left: 2),
          child: Text(
            title,
            style: typo.labelMedium.withColor(context.theme.colors.textMuted),
          ),
        ),
        Row(
          children: [
            for (var i = 0; i < 6; i++)
              Expanded(
                child: i < items.length
                    ? _Tile(item: items[i], onTap: () => onInsert(items[i]))
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final InsertItem item;
  final VoidCallback onTap;

  const _Tile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final label = item.label(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: MInkWell.fade(
        semanticButton: false,
        onTap: onTap,
        child: Column(
          spacing: 7,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: .center,
              decoration: MuiShape.decoration(
                color: colors.fill,
                borderRadius: .circular(MuiRadius.forHeight(48)),
              ),
              child: Icon(item.icon, size: 21, color: colors.text),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: .ellipsis,
              style: context.theme.typography.labelMedium.withColor(
                colors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
