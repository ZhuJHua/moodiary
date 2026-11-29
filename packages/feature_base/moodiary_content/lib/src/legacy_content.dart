import 'markdown_to_tiptap.dart';
import 'media_markup.dart';
import 'quill_delta.dart';
import 'quill_to_tiptap.dart';
import 'tiptap_content.dart';

String convertLegacyContentToTiptap({
  required String type,
  required String content,
  String contentText = '',
  List<String> images = const [],
  List<String> audios = const [],
  List<String> videos = const [],
  List<String> files = const [],
}) {
  String markdown(String text) =>
      MarkdownToTiptap.convert(text) ?? TiptapContent.wrapPlainText(text);

  final String document;
  if (content.trim().isEmpty) {
    document = TiptapContent.wrapPlainText(MediaMarkup.body(contentText));
  } else if (type == 'tiptap') {
    document = TiptapContent.normalize(content);
  } else if (type == 'markdown') {
    document = markdown(content);
  } else {
    final converted = QuillDeltaToTiptap.convert(content);
    if (converted != null) {
      document = converted;
    } else {
      final plain = QuillDelta.plainText(content);
      document = markdown(
        plain == null || plain.trim().isEmpty ? content : plain,
      );
    }
  }
  return TiptapContent.ensureMedia(
    document,
    images: images,
    audios: audios,
    videos: videos,
    files: files,
  );
}
