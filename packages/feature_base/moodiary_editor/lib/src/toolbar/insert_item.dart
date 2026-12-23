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
