import 'dart:async';

import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_mobile/app/picker/asset_file.dart';
import 'package:moodiary_mobile/app/picker/camera.dart';
import 'package:moodiary_mobile/app/picker/capture_tile.dart';
import 'package:moodiary_mobile/app/picker/i18n/localizations.dart';
import 'package:moodiary_mobile/app/picker/picker_delegate.dart';
import 'package:moodiary_mobile/app/picker/picker_route.dart';
import 'package:moodiary_mobile/app/picker/picker_scope.dart';
import 'package:mui/mui.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

abstract final class MAssetPicker {
  static Future<List<XFile>> pickImages(
    BuildContext context, {
    int maxAssets = 9,
  }) async {
    final assets = await _push(context, .image, maxAssets: maxAssets);
    if (assets == null || assets.isEmpty) return const [];
    return _materialize(assets);
  }

  static Future<XFile?> pickVideo(BuildContext context) async {
    final assets = await _push(context, .video, maxAssets: 1);
    if (assets == null || assets.isEmpty) return null;
    final files = await _materialize(assets);
    return files.isEmpty ? null : files.first;
  }

  static Future<XFile?> takePhoto() async {
    final asset = await MoodiaryCamera.takePhoto();
    if (asset == null) return null;
    final files = await _materialize([asset]);
    return files.firstOrNull;
  }

  static Future<List<AssetEntity>?> _push(
    BuildContext context,
    RequestType type, {
    required int maxAssets,
  }) async {
    const requestOption = PermissionRequestOption(
      androidPermission: AndroidPermission(
        type: RequestType.common,
        mediaLocation: false,
      ),
    );
    final permission = await _permission(context, requestOption);
    if (permission == null || !context.mounted) return null;

    final provider = DefaultAssetPickerProvider(
      maxAssets: maxAssets,
      requestType: type,
    );
    final theme = context.theme;
    final video = type == RequestType.video;
    final delegate = MoodiaryPickerDelegate(
      provider: provider,
      initialPermission: permission,
      mui: theme,
      recentLabel: context.pickerL10n.recentAlbum,
      textDelegate: assetPickerTextDelegateFromLocale(
        Localizations.maybeLocaleOf(context),
      ),
      specialItems: [
        SpecialItem<AssetPathEntity>(
          // iOS reverses the grid by default, which would put this tile last.
          position: .prepend,
          builder: (itemContext, path, state) => path?.isAll != true
              ? null
              : CaptureTile(
                  video: video,
                  onTap: () => unawaited(
                    _captureInto(itemContext, provider, video: video),
                  ),
                ),
        ),
      ],
    );

    final navigator = Navigator.of(context, rootNavigator: true);
    unawaited(
      MoodiaryCamera.retrieveLost().then((lost) {
        if (lost != null) _prepend(provider, lost);
      }),
    );
    return navigator.push<List<AssetEntity>>(
      PickerPageRoute<List<AssetEntity>>(
        motion: theme.motion,
        barrierColor: theme.colors.scrim.withValues(
          alpha: theme.states.barrierOpacity,
        ),
        builder: (_) => PickerScope(
          theme: delegate.mui,
          child:
              AssetPicker<AssetEntity, AssetPathEntity, MoodiaryPickerDelegate>(
                permissionRequestOption: requestOption,
                builder: delegate,
              ),
        ),
      ),
    );
  }

  static Future<void> _captureInto(
    BuildContext context,
    DefaultAssetPickerProvider provider, {
    required bool video,
  }) async {
    final entity = video
        ? await MoodiaryCamera.recordVideo()
        : await MoodiaryCamera.takePhoto();
    if (entity == null) {
      if (context.mounted) {
        toast.error(message: context.pickerL10n.captureFailed);
      }
      return;
    }
    _prepend(provider, entity);
    if (provider.maxAssets == 1 && context.mounted) {
      Navigator.maybeOf(context)?.maybePop(provider.selectedAssets);
    }
  }

  static void _prepend(
    DefaultAssetPickerProvider provider,
    AssetEntity entity,
  ) {
    final assets = provider.currentAssets.toList()
      ..removeWhere((e) => e.id == entity.id)
      ..insert(0, entity);
    provider
      ..currentAssets = assets
      ..totalAssetsCount = assets.length;
    provider.selectAsset(entity);
  }

  static Future<PermissionState?> _permission(
    BuildContext context,
    PermissionRequestOption requestOption,
  ) async {
    try {
      return await AssetPicker.permissionCheck(requestOption: requestOption);
    } catch (e) {
      logger.d('picker permission check failed: $e');
      if (context.mounted) {
        toast.error(message: context.pickerL10n.permissionDenied);
      }
      return null;
    }
  }

  static Future<List<XFile>> _materialize(List<AssetEntity> assets) async {
    final task = toast.block();
    try {
      return await assetsToFiles(assets);
    } finally {
      await task.done();
    }
  }
}
