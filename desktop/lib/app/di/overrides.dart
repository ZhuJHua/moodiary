import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/di/app_startup.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_local_ai/moodiary_local_ai.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

List<Override> buildDesktopPortOverrides() {
  return [
    localAssistantProvider.overrideWith(
      (ref) => ref.watch(deviceAssistantProvider),
    ),
    semanticSearchProvider.overrideWith(
      (ref) => ref.watch(hybridSearchProvider),
    ),
    startupContributionsProvider.overrideWithValue([
      desktopStartupContribution,
      syncStartupContribution,
      reminderStartupContribution,
      mcpStartupContribution,
      localAiStartupContribution,
    ]),
    resetDataActionProvider.overrideWith(
      (ref) =>
          () => desktopWindow.exitBarrier.runReset(() async {
            try {
              await resetAllData(ref);
            } finally {
              ref.invalidate(modelStoreProvider);
            }
          }),
    ),
    themeBuilderProvider.overrideWithValue(
      ThemeBuilder(density: const MuiDensity.pointer()),
    ),
    httpClientProvider.overrideWith(
      (ref) =>
          RustHttpClient(onError: (message) => toast.error(message: message)),
    ),
    notificationPermissionProvider.overrideWith(
      (ref) => DeviceNotificationPermission(),
    ),
    filePickerProvider.overrideWith(
      (ref) => NativeFilePicker(
        onImagesSkipped: (count) =>
            toast.info(message: l10n.picker.imagesSkipped(count: count)),
      ),
    ),
    heifDecoderProvider.overrideWith((ref) => PlatformHeifDecoder()),
    videoPlayerPortFactoryProvider.overrideWithValue(createVideoPlaybackPort),
    videoSurfaceBuilderProvider.overrideWithValue(buildVideoSurface),
    videoAmbientPortFactoryProvider.overrideWithValue(() => const {}),
    backupArchiveProvider.overrideWith(
      (ref) => SyncBackupArchive(ref.watch(localArchiveProvider)),
    ),
    legacyDataExporterProvider.overrideWith(
      (ref) => SyncLegacyDataExporter(
        support: PlatformService.get().applicationSupportDirectory,
        cache: PlatformService.get().applicationCacheDirectory,
      ),
    ),
    diaryShareHandlerProvider.overrideWith(
      (ref) => shareDesktopDiary(
        ref.watch(openDiaryRegistryProvider),
        desktopWindow.canDeliver,
      ),
    ),
  ];
}
