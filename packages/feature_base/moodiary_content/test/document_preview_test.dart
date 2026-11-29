import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';

void main() {
  test('legacy title matches marked H1 runs and stays literal when inserted', () {
    const legacy =
        '{"type":"doc","attrs":{"v":2},"content":[{"type":"heading","attrs":{"level":1},"content":[{"type":"text","text":"A"},{"type":"text","text":"B","marks":[{"type":"bold"}]}]}]}';
    final current = TiptapContent.embedLegacyTitle(legacy, ' AB ');
    expect(TiptapContent.rawVersion(legacy), 2);
    expect(TiptapContent.rawVersion(current), 3);
    expect(TiptapContent.parse(current).plainText, 'AB');
    expect(TiptapContent.embedLegacyTitle(current, 'stale'), current);
    final forced = TiptapContent.embedLegacyTitle(
      current,
      ' **literal** ',
      force: true,
    );
    expect(TiptapContent.parse(forced).headings, [
      (level: 1, text: '**literal**'),
      (level: 1, text: 'AB'),
    ]);
  });

  test('extractLeadHeading matches strictly first-block H1', () {
    expect(
      TiptapContent.extractLeadHeading(
        MarkdownToTiptap.convert('# **Head**\n\nBody')!,
      ),
      'Head',
    );
    expect(
      TiptapContent.extractLeadHeading(
        MarkdownToTiptap.convert('## Subhead\n\n# Later')!,
      ),
      isEmpty,
    );
    expect(
      TiptapContent.extractLeadHeading(
        MarkdownToTiptap.convert('![photo](image-1.png)\n\n# After image')!,
      ),
      isEmpty,
    );
  });

  test('diaryPlainPreview strips media markup, skips lead heading and keeps line breaks', () {
    final media = MediaMarkup.mark(MediaKind.image, 'photo.jpg');
    expect(
      diaryPlainPreview('Head\n\n$media\nLine 1\nLine 2', heading: 'Head'),
      'Line 1\nLine 2',
    );
    expect(diaryPlainPreview('Head', heading: 'Head'), isEmpty);
    expect(
      diaryPlainPreview('Line 1\nLine 2\nLine 3', maxLines: 2),
      'Line 1\nLine 2…',
    );
    expect(diaryPlainPreview('before\u0000after'), 'before');
    expect(diaryPlainPreview('👩🏽‍💻éXYZ', maxChars: 3), '👩🏽‍💻é…');
    expect(diaryPlainPreview(media), isEmpty);
    final audio = MediaMarkup.mark(MediaKind.audio, 'recording');
    expect(
      diarySnippet(' \n$audio\t👩🏽‍💻   é end ', maxChars: 4),
      '👩🏽‍💻 é…',
    );
    expect(diarySnippet(audio), isEmpty);
  });
}
