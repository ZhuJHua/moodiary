import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_mobile/app/di/app_startup.dart';
import 'package:moodiary_mobile/app/media/video_ambient_port_impl.dart';
import 'package:moodiary_mobile/app/picker/device_photo_camera.dart';
import 'package:moodiary_mobile/app/picker/mobile_file_picker.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

NativePhotoLibrary _createPhotoLibrary() => NativePhotoLibrary(
  albumName: (type) => switch (type) {
    PhotoAlbumType.recents => l10n.picker.recentAlbum,
    PhotoAlbumType.videos => l10n.media.videos,
    PhotoAlbumType.favourites => l10n.picker.favouritesAlbum,
    PhotoAlbumType.camera => l10n.picker.cameraAlbum,
    PhotoAlbumType.screenshots => l10n.picker.screenshotsAlbum,
    PhotoAlbumType.selfies => l10n.picker.selfiesAlbum,
    PhotoAlbumType.other => '',
  },
);

List<Override> buildMobilePortOverrides() => [
  startupContributionsProvider.overrideWithValue([
    mobileStartupContribution,
    syncStartupContribution,
    reminderStartupContribution,
    mcpStartupContribution,
  ]),
  httpClientProvider.overrideWith(
    (ref) =>
        RustHttpClient(onError: (message) => toast.error(message: message)),
  ),
  notificationPermissionProvider.overrideWith(
    (ref) => DeviceNotificationPermission(),
  ),
  filePickerProvider.overrideWith(
    (ref) => MobileFilePicker(ref.watch(photoLibraryProvider)!),
  ),
  photoLibraryProvider.overrideWith((ref) {
    final library = _createPhotoLibrary();
    ref.onDispose(library.dispose);
    return library;
  }),
  photoCameraProvider.overrideWith(
    (ref) => DevicePhotoCamera(ref.watch(photoLibraryProvider)!),
  ),
  heifDecoderProvider.overrideWith((ref) => PlatformHeifDecoder()),
  videoPlayerPortFactoryProvider.overrideWithValue(createVideoPlaybackPort),
  videoSurfaceBuilderProvider.overrideWithValue(buildVideoSurface),
  videoAmbientPortFactoryProvider.overrideWithValue(defaultVideoAmbientPorts),
  backupArchiveProvider.overrideWith(
    (ref) => SyncBackupArchive(ref.watch(localArchiveProvider)),
  ),
  legacyDataExporterProvider.overrideWith(
    (ref) => SyncLegacyDataExporter(
      support: PlatformService.get().applicationSupportDirectory,
      cache: PlatformService.get().applicationCacheDirectory,
    ),
  ),
  diaryShareHandlerProvider.overrideWithValue(showMobileDiaryShareSheet),
];
