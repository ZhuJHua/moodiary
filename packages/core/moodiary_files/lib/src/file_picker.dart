import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart' as fp;
import 'package:flutter/widgets.dart';

abstract class IFilePicker {
  bool get canTakePhoto;

  Future<List<XFile>> pickImages(BuildContext context, {int maxAssets = 9});

  Future<XFile?> pickVideo(BuildContext context);

  Future<XFile?> takePhoto();

  Future<XFile?> pickAudio();

  Future<XFile?> pickFile({List<String>? allowedExtensions});
}

abstract class NativeFileDialogs implements IFilePicker {
  @override
  Future<XFile?> pickAudio() async {
    final res = await fp.FilePicker.pickFile(type: .audio);
    return res?.xFile;
  }

  @override
  Future<XFile?> pickFile({List<String>? allowedExtensions}) async {
    final res = await fp.FilePicker.pickFile(
      type: allowedExtensions == null ? .any : .custom,
      allowedExtensions: allowedExtensions,
    );
    return res?.xFile;
  }
}

class NativeFilePicker extends NativeFileDialogs {
  NativeFilePicker({required this.onImagesSkipped});

  final ValueChanged<int> onImagesSkipped;

  static const imageExtensions = [
    'jpg',
    'jpeg',
    'png',
    'gif',
    'bmp',
    'webp',
    'heic',
    'heif',
  ];
  static const _videoExtensions = ['mp4', 'm4v', 'mov'];

  @override
  bool get canTakePhoto => false;

  @protected
  Future<List<XFile>> selectImages() async => [
    for (final image in await fp.FilePicker.pickFiles(
      type: .custom,
      allowedExtensions: imageExtensions,
    ))
      image.xFile,
  ];

  @override
  Future<List<XFile>> pickImages(
    BuildContext context, {
    int maxAssets = 9,
  }) async {
    if (maxAssets <= 0) return const [];
    if (maxAssets == 1) {
      final image = await pickFile(allowedExtensions: imageExtensions);
      return [?image];
    }
    final result = await selectImages();
    if (result.length <= maxAssets) return result;
    onImagesSkipped(result.length - maxAssets);
    return result.sublist(0, maxAssets);
  }

  @override
  Future<XFile?> pickVideo(BuildContext context) async {
    final file = await pickFile(allowedExtensions: _videoExtensions);
    if (file == null ||
        !_videoExtensions.any(
          (ext) => file.name.toLowerCase().endsWith('.$ext'),
        )) {
      return null;
    }
    return file;
  }

  @override
  Future<XFile?> takePhoto() async => null;
}
