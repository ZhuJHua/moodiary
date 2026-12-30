import 'dart:io';

import 'package:image_picker/image_picker.dart' as ip;
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart'
    show ImagePickerPlatform;
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

class MobileFilePicker extends NativeFileDialogs implements MobilePhotoCamera {
  MobileFilePicker(this.library) {
    if (ImagePickerPlatform.instance case final ImagePickerAndroid android) {
      android.useAndroidPhotoPicker = true;
    }
  }
  final _android = ImagePickerPlatform.instance is ImagePickerAndroid;
  final PhotoLibrary library;
  final _camera = ip.ImagePicker();

  @override
  bool get canTakePhoto => true;

  @override
  Future<List<XFile>> pickImages(
    BuildContext context, {
    int maxAssets = 9,
  }) async {
    final assets = await MobilePhotoPickerPage.pick(
      context,
      kind: .image,
      limit: maxAssets,
      camera: this,
    );
    if (!context.mounted) return const [];
    return _files(assets, context);
  }

  @override
  Future<XFile?> pickVideo(BuildContext context) async {
    final assets = await MobilePhotoPickerPage.pick(
      context,
      kind: .video,
      camera: this,
    );
    if (!context.mounted) return null;
    return (await _files(assets, context)).firstOrNull;
  }

  Future<List<XFile>> _files(
    List<PhotoAsset> assets, [
    BuildContext? context,
  ]) async {
    final files = <XFile>[];
    for (final a in assets) {
      if (a is MobileSystemPhoto) {
        files.add(a.file);
        continue;
      }
      while (true) {
        try {
          final file = await library.export(a.id).result;
          files.add(XFile(file.path, mimeType: file.mime, name: file.name));
          break;
        } catch (error) {
          final reason = error is PhotoException
              ? error.code
              : PhotoError.unknown;
          if (context == null) {
            toast.error(message: reason.messageFor(l10n));
            break;
          }
          if (!context.mounted) return files;
          final retry = await MAlert.confirm(
            context,
            title: reason.messageFor(context.l10n),
            confirmLabel: context.l10n.common.retry,
            cancelLabel: context.l10n.picker.remove,
          );
          if (!retry) break;
        }
      }
    }
    return files;
  }

  @override
  Future<List<MobileSystemPhoto>> pickSystem(PhotoKind kind, int limit) async {
    if (limit <= 0) return const [];
    final files = switch (kind) {
      .video => <XFile>[
        ?await _camera.pickVideo(source: ip.ImageSource.gallery),
      ],
      .image => await _camera.pickMultiImage(
        limit: limit,
        requestFullMetadata: false,
      ),
      .all => await _camera.pickMultipleMedia(
        limit: limit,
        requestFullMetadata: false,
      ),
    };
    return [
      for (final file in files.take(limit))
        MobileSystemPhoto(
          file,
          isVideo:
              kind == .video ||
              kind == .all &&
                  ((file.mimeType ?? await sniffFileMime(file.path))
                          ?.startsWith('video/') ??
                      FileExtensions.isVideo(file.path)),
        ),
    ];
  }

  @override
  Future<XFile?> takePhoto() async {
    final asset = await capture(video: false);
    return asset == null ? null : (await _files([asset])).firstOrNull;
  }

  @override
  Future<PhotoAsset?> capture({required bool video}) async {
    // Exporting the saved shot requires library access even on scoped storage.
    var access = await library.access();
    if (access == .notDetermined || access == .denied) {
      access = await library.request();
    }
    if (access != .limited && access != .full) {
      toast.error(message: l10n.picker.permissionDenied);
      return null;
    }
    // Setting imageQuality on Android loses EXIF orientation.
    if (_android) MoodiaryKVs.cameraPending.set(true);
    final XFile? file;
    try {
      file = video
          ? await _camera.pickVideo(source: ip.ImageSource.camera)
          : await _camera.pickImage(source: ip.ImageSource.camera);
    } finally {
      if (_android) MoodiaryKVs.cameraPending.remove();
    }
    return file == null ? null : _save(file.path, video);
  }

  @override
  Future<PhotoAsset?> recover() async {
    if (!_android) return null;
    final camera = MoodiaryKVs.cameraPending.get() == true;
    if (camera) MoodiaryKVs.cameraPending.remove();
    final lost = await _camera.retrieveLostData();
    if (!camera) return null;
    if (lost.exception case final error?) throw error;
    final file = lost.file;
    return file == null
        ? null
        : _save(file.path, lost.type == ip.RetrieveType.video);
  }

  Future<PhotoAsset> _save(String path, bool video) async {
    final asset = await library.save(path, isVideo: video);
    File(path).delete().ignore();
    return asset;
  }
}
