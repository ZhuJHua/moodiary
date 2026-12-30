import 'dart:io';

import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart' as ip;
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

class DevicePhotoCamera implements PhotoCamera {
  DevicePhotoCamera(this._library);

  final PhotoLibrary _library;
  final _camera = ip.ImagePicker();

  @override
  Future<PhotoAsset?> capture({required bool video}) async {
    if (!(await _library.ensureAccess()).readable) {
      toast.error(message: l10n.picker.permissionDenied);
      return null;
    }
    final XFile? shot;
    try {
      shot = video
          ? await _camera.pickVideo(source: .camera)
          // No imageQuality: Android would re-encode and lose EXIF orientation.
          : await _camera.pickImage(source: .camera);
    } on PlatformException catch (e) {
      if (!e.code.startsWith('camera_access')) rethrow;
      toast.error(message: l10n.picker.cameraDenied);
      return null;
    }
    if (shot == null) return null;
    final asset = await _library.save(shot.path, isVideo: video);
    File(shot.path).delete().ignore();
    return asset;
  }
}
