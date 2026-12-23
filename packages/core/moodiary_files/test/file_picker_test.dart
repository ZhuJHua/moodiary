import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';

class _Picker extends NativeFilePicker {
  _Picker({required super.onImagesSkipped});

  List<String>? extensions;
  XFile? selection;

  @override
  Future<XFile?> pickFile({List<String>? allowedExtensions}) async {
    extensions = allowedExtensions;
    return selection;
  }

  @override
  Future<List<XFile>> selectImages() async => [
    for (var i = 0; i < 5; ++i) XFile('$i.jpg'),
  ];
}

void main() {
  testWidgets(
    'desktop dialogs offer HEIF images and only supported video containers',
    (tester) async {
      await tester.pumpWidget(const SizedBox());
      final context = tester.element(find.byType(SizedBox));
      final picker = _Picker(onImagesSkipped: (_) {});
      await picker.pickImages(context, maxAssets: 1);
      expect(picker.extensions, containsAll(['jpg', 'png', 'heic', 'heif']));
      picker.selection = XFile('clip.MOV');
      expect(await picker.pickVideo(context), picker.selection);
      expect(picker.extensions, ['mp4', 'm4v', 'mov']);
      picker.selection = XFile('clip.mkv');
      expect(await picker.pickVideo(context), isNull);
    },
  );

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
