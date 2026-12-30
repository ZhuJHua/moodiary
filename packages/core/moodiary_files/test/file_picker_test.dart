import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';

class _Picker extends NativeFilePicker {
  _Picker({required super.onImagesSkipped});

  List<String>? extensions;

  @override
  Future<XFile?> pickFile({List<String>? allowedExtensions}) async {
    extensions = allowedExtensions;
    return null;
  }

  @override
  Future<List<XFile>> selectImages() async => [
    for (var i = 0; i < 5; ++i) XFile('$i.jpg'),
  ];
}

void main() {
  test('drop and import filters match only complete file extensions', () {
    expect(FileExtensions.isMarkdown('a.MD'), isTrue);
    expect(FileExtensions.isMarkdown('b.Markdown'), isTrue);
    expect(FileExtensions.isMarkdown('c.md.txt'), isFalse);
    expect(FileExtensions.isZip('d.ZIP'), isTrue);
    expect(FileExtensions.isAudio('e.Opus'), isTrue);
    expect(FileExtensions.isImage('f.HEIF'), isTrue);
    expect(FileExtensions.isImage('jpg'), isFalse);
    expect(FileExtensions.isTextDocument('notes.MD'), isTrue);
    expect(FileExtensions.isTextDocument('data.JSON'), isTrue);
    expect(FileExtensions.isTextDocument('main.dart'), isTrue);
    expect(FileExtensions.isTextDocument('photo.png'), isFalse);
    expect(FileExtensions.isTextDocument('archive.zip'), isFalse);
    expect(FileExtensions.isTextDocument('txt'), isFalse);
  });

  testWidgets('desktop dialogs offer HEIF images', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final picker = _Picker(onImagesSkipped: (_) {});
    await picker.pickImages(context, maxAssets: 1);
    expect(picker.extensions, containsAll(['jpg', 'png', 'heic', 'heif']));
  });

  testWidgets(
    'reports the precise number of images skipped only over the limit',
    (tester) async {
      await tester.pumpWidget(const SizedBox());
      final context = tester.element(find.byType(SizedBox));
      final skipped = <int>[];
      final picker = _Picker(onImagesSkipped: skipped.add);
      expect(await picker.pickImages(context, maxAssets: 5), hasLength(5));
      expect(skipped, isEmpty);
      final images = await picker.pickImages(context, maxAssets: 2);
      expect(images.map((image) => image.name), ['0.jpg', '1.jpg']);
      expect(skipped, [3]);
    },
  );
}
