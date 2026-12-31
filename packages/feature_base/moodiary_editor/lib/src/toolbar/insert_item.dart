import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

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
    final l10n = context.l10n;
    return switch (this) {
      gallery => l10n.editor.toolbar.gallery,
      camera => l10n.editor.toolbar.camera,
      video => l10n.editor.toolbar.video,
      record => l10n.editor.toolbar.record,
      audio => l10n.editor.toolbar.audio,
      attachment => l10n.editor.toolbar.attachment,
      table => l10n.editor.toolbar.table,
      divider => l10n.editor.toolbar.divider,
      quote => l10n.editor.toolbar.quote,
      codeBlock => l10n.editor.toolbar.codeBlock,
      task => l10n.editor.toolbar.task,
      diaryLink => l10n.editor.toolbar.diaryLink,
    };
  }
}
