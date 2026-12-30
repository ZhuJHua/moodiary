import 'dart:async';
import 'dart:io';

import 'package:fast_image/fast_image.dart';
import 'package:fc_native_video_thumbnail/fc_native_video_thumbnail.dart';
import 'package:flutter/painting.dart';
import 'package:gal/gal.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:path/path.dart';

class MediaManager {
  static final _thumbnail = FcNativeVideoThumbnail();

  // Resolve both sides so an escaping symlink can't pass as a direct child.
  static Future<bool> _isManaged(String path, MediaType type) async {
    final name = basename(path);
    if (!name.startsWith('${type.value}-')) return false;
    try {
      final root = await Directory(AppFiles.getRealPath(type.value, ''))
          .resolveSymbolicLinks();
      final source = await File(path).resolveSymbolicLinks();
      return equals(source, join(root, name)) && await File(source).exists();
    } on FileSystemException {
      return false;
    }
  }

  static Future<Map<String, String>> saveImages({
    required List<XFile> imageFileList,
    IHeifDecoder? decoder,
  }) async {
    final imageNameMap = <String, String>{};
    await Future.wait(
      imageFileList.map((imageFile) async {
        final name = await saveImage(imageFile, decoder: decoder);
        if (name != null) imageNameMap[imageFile.path] = name;
      }),
    );
    return imageNameMap;
  }

  static Future<String?> saveImage(
    XFile imageFile, {
    IHeifDecoder? decoder,
    bool reuseExisting = true,
  }) async {
    final srcName = basename(imageFile.path);
    if (reuseExisting && await _isManaged(imageFile.path, .image)) {
      MediaHolds.add(.image, srcName);
      return srcName;
    }
    try {
      final mime = await sniffFileMime(imageFile.path);
      final String name;
      if (mime == 'image/heic' || mime == 'image/heif') {
        if (decoder == null) {
          throw StateError('IHeifDecoder is required to convert HEIC/HEIF');
        }
        name = 'image-${uuidV7()}.jpg';
        MediaHolds.add(.image, name);
        final out = await decoder.convert(
          imageFile.path,
          outputPath: AppFiles.getRealPath('image', name),
        );
        if (out == null) return null;
      } else {
        name = 'image-${uuidV7()}${_extensionFor(mime, imageFile.path)}';
        MediaHolds.add(.image, name);
        await imageFile.saveTo(AppFiles.getRealPath('image', name));
      }
      unawaited(FastImageDerivatives.warm(AppFiles.getRealPath('image', name)));
      return name;
    } catch (e) {
      logger.d('saveImage failed: ${imageFile.path} ($e)');
      return null;
    }
  }

  static final RegExp _safeExtension = RegExp(r'^\.[a-z0-9]{1,10}$');

  static Future<({String name, String fileName, String? mime, int size})?>
  saveAttachment(XFile file, {String? originalFileName}) async {
    final fileName =
        originalFileName ??
        (file.name.isNotEmpty ? file.name : basename(file.path));
    final ext = extension(fileName).toLowerCase();
    final name =
        'file-${uuidV7()}${_safeExtension.hasMatch(ext) ? ext : '.bin'}';
    final target = AppFiles.getRealPath(MediaType.file.value, name);
    try {
      MediaHolds.add(.file, name);
      await file.saveTo(target);
      return (
        name: name,
        fileName: fileName,
        mime: file.mimeType ?? await sniffFileMime(target),
        size: await File(target).length(),
      );
    } catch (e) {
      logger.d('saveAttachment failed: ${file.path} ($e)');
      await AppFiles.deleteFile(target);
      return null;
    }
  }

  static String _extensionFor(String? mime, String path) {
    return switch (mime) {
      'image/jpeg' => '.jpg',
      'image/png' => '.png',
      'image/webp' => '.webp',
      'image/gif' => '.gif',
      'image/bmp' => '.bmp',
      _ => extension(path).isNotEmpty ? extension(path).toLowerCase() : '.jpg',
    };
  }

  static Future<Map<String, String>> saveVideo({
    required List<XFile> videoFileList,
    bool reuseExisting = true,
  }) async {
    final Map<String, String> videoNameMap = {};

    await Future.wait(
      videoFileList.map((videoFile) async {
        if (reuseExisting && await _isManaged(videoFile.path, .video)) {
          MediaHolds.add(.video, basename(videoFile.path));
          videoNameMap[videoFile.path] = basename(videoFile.path);
          return;
        }
        final uuid = uuidV7();
        final videoName = 'video-$uuid.mp4';
        MediaHolds.add(.video, videoName);
        videoNameMap[videoFile.path] = videoName;
        try {
          await videoFile.saveTo(AppFiles.getRealPath('video', videoName));
          await _getVideoThumbnail(
            videoFile,
            AppFiles.getRealPath('thumbnail', videoName),
          );
        } catch (_) {
          await deleteVideo(videoName);
          rethrow;
        }
      }),
    );

    return videoNameMap;
  }

  static Future<void> deleteVideo(String name) async {
    await Future.wait([
      AppFiles.deleteFile(AppFiles.getRealPath('video', name)),
      AppFiles.deleteFile(AppFiles.getRealPath('thumbnail', name)),
    ]);
  }

  static Future<void> regenerateMissingThumbnails() async {
    String getThumbnailPath(String videoName) =>
        AppFiles.getRealPath('thumbnail', videoName);

    final videoDir = Directory(AppFiles.getRealPath('video', ''));
    if (!videoDir.existsSync()) return;

    final videoFiles = videoDir.listSync().whereType<File>();
    for (final videoFile in videoFiles) {
      if (videoFile.path.contains('thumbnail')) continue;
      final videoName = basename(videoFile.path);
      final thumbnailPath = getThumbnailPath(videoName);
      if (!File(thumbnailPath).existsSync()) {
        logger.d("Thumbnail missing for $videoName. Regenerating...");

        try {
          await _getVideoThumbnail(XFile(videoFile.path), thumbnailPath);

          logger.d("Thumbnail regenerated for $videoName.");
        } catch (e) {
          logger.d("Failed to regenerate thumbnail for $videoName: $e");
        }
      } else {
        logger.d("Thumbnail exists for $videoName.");
      }
    }
  }

  static Future<Size> getImageSize(ImageProvider imageProvider) async {
    final Completer<Size> completer = Completer<Size>();
    final ImageStream stream = imageProvider.resolve(
      const ImageConfiguration(),
    );
    stream.addListener(
      ImageStreamListener((ImageInfo info, bool _) {
        final Size size = Size(
          info.image.width.toDouble(),
          info.image.height.toDouble(),
        );
        completer.complete(size);
      }),
    );
    return completer.future;
  }

  static Future<bool> _getVideoThumbnail(XFile xFile, String destPath) async {
    MediaHolds.add(.video, basename(destPath));
    // 1280 is the width of the medium image tier; covers match it.
    const size = 1280;
    return await _thumbnail.saveThumbnailToFile(
      srcFile: xFile.path,
      destFile: destPath,
      width: size,
      height: size,
      format: 'jpeg',
      quality: 90,
    );
  }

  static Future<bool> saveToGallery({
    required String path,
    required MediaType type,
  }) async {
    try {
      final hasPermission = await Gal.hasPermission(toAlbum: true);
      if (!hasPermission) await Gal.requestPermission(toAlbum: true);
      if (type == .video) {
        await Gal.putVideo(path, album: 'Moodiary');
      } else {
        await Gal.putImage(path, album: 'Moodiary');
      }
      return true;
    } catch (e) {
      logger.d('saveToGallery failed: $e');
      return false;
    }
  }

  static DateTime? extractDateFromUUID(String uuid) {
    final timestampHex = uuid.replaceAll('-', '').substring(0, 12);
    final timestampInt = int.tryParse(timestampHex, radix: 16);
    if (timestampInt == null) return null;
    return .fromMillisecondsSinceEpoch(timestampInt);
  }
}
