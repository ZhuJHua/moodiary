import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

class MobileFilePicker extends NativeFileDialogs {
  MobileFilePicker(this._library);

  final PhotoLibrary _library;

  @override
  Future<List<XFile>> pickImages(
    BuildContext context, {
    int maxAssets = 9,
  }) async {
    final assets = await MobilePhotoPickerPage.pick(
      context,
      kind: .image,
      limit: maxAssets,
    );
    if (!context.mounted) return const [];
    return _files(assets, context);
  }

  @override
  Future<XFile?> pickVideo(BuildContext context) async {
    final assets = await MobilePhotoPickerPage.pick(context, kind: .video);
    if (!context.mounted) return null;
    return (await _files(assets, context)).firstOrNull;
  }

  Future<List<XFile>> _files(
    List<PhotoAsset> assets,
    BuildContext context,
  ) async {
    final files = <XFile>[];
    for (final a in assets) {
      while (true) {
        final task = toast.block();
        try {
          final file = await _library
              .export(a.id)
              .result
              .whenComplete(task.done);
          files.add(XFile(file.path, mimeType: file.mime, name: file.name));
          break;
        } catch (error) {
          final reason = error is PhotoException
              ? error.code
              : PhotoError.unknown;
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
}
