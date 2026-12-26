import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart' as fp;
import 'package:flutter/widgets.dart';

import 'file_extensions.dart';

abstract class IFilePicker {
  bool get canTakePhoto;

  Future<List<XFile>> pickImages(BuildContext context, {int maxAssets = 9});

  Future<XFile?> pickVideo(BuildContext context);

  Future<XFile?> takePhoto();

  Future<XFile?> pickAudio();

  Future<XFile?> pickFile({List<String>? allowedExtensions});

  Future<List<XFile>> pickFiles({List<String>? allowedExtensions});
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

  @override
  Future<List<XFile>> pickFiles({List<String>? allowedExtensions}) async => [
    for (final file in await fp.FilePicker.pickFiles(
      type: allowedExtensions == null ? .any : .custom,
      allowedExtensions: allowedExtensions,
    ))
      file.xFile,
  ];
}

class NativeFilePicker extends NativeFileDialogs {
  NativeFilePicker({required this.onImagesSkipped});

  final ValueChanged<int> onImagesSkipped;

  @override
  bool get canTakePhoto => false;

  @protected
  Future<List<XFile>> selectImages() =>
      pickFiles(allowedExtensions: FileExtensions.images);

  @override
  Future<List<XFile>> pickImages(
    BuildContext context, {
    int maxAssets = 9,
  }) async {
    if (maxAssets <= 0) return const [];
    if (maxAssets == 1) {
      final image = await pickFile(allowedExtensions: FileExtensions.images);
      return [?image];
    }
    final result = await selectImages();
    if (result.length <= maxAssets) return result;
    onImagesSkipped(result.length - maxAssets);
    return result.sublist(0, maxAssets);
  }

  @override
  Future<XFile?> pickVideo(BuildContext context) async {
    final file = await pickFile(allowedExtensions: FileExtensions.videos);
    if (file == null || !FileExtensions.isVideo(file.name)) {
      return null;
    }
    return file;
  }

  @override
  Future<XFile?> takePhoto() async => null;
}
