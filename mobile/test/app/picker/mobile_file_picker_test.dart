import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_mobile/app/picker/mobile_file_picker.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

class _Android extends ImagePickerAndroid {
  _Android(this.path);
  final String path;
  int consumed = 0;

  @override
  Future<LostDataResponse> getLostData() async {
    consumed++;
    return LostDataResponse(file: XFile(path), type: RetrieveType.image);
  }

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    expect(source, ImageSource.camera);
    expect(MoodiaryKVs.cameraPending.get(), isTrue);
    return null;
  }
}

class _Library extends Fake implements PhotoLibrary {
  int saves = 0;
  @override
  Future<PhotoAccess> access() async => .full;
  @override
  Future<PhotoAsset> save(String path, {required bool isVideo}) async {
    saves++;
    return PhotoAsset(
      id: path,
      isVideo: isVideo,
      width: 1,
      height: 1,
      createdMs: 0,
      modifiedMs: 0,
      durationMs: 0,
      isFavourite: false,
    );
  }
}

void main() {
  test(
    'Android consumes gallery recovery but only saves a pending camera shot',
    () async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      final original = ImagePickerPlatform.instance;
      addTearDown(() => ImagePickerPlatform.instance = original);
      final root = Directory.systemTemp.createTempSync('camera-');
      addTearDown(() => root.deleteSync(recursive: true));
      final android = _Android('${root.path}/shot.jpg');
      ImagePickerPlatform.instance = android;
      final library = _Library();
      final picker = MobileFilePicker(library);
      expect(android.useAndroidPhotoPicker, isTrue);
      await picker.capture(video: false);
      expect(MoodiaryKVs.cameraPending.get(), isFalse);
      expect(await picker.recover(), isNull);
      expect(android.consumed, 1);
      expect(library.saves, 0);
      MoodiaryKVs.cameraPending.set(true);
      expect((await picker.recover())?.id, android.path);
      expect(MoodiaryKVs.cameraPending.get(), isFalse);
      expect(library.saves, 1);
      expect(await picker.recover(), isNull);
      expect(android.consumed, 3);
    },
  );
}
