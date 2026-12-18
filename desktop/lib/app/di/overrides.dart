import 'dart:io';

import 'package:flutter/services.dart' show ServicesBinding;
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/di/app_startup.dart';
import 'package:moodiary_desktop/app/shell/diary_export.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

List<Override> buildDesktopPortOverrides() => [
  startupContributionsProvider.overrideWithValue([
    desktopStartupContribution,
    syncStartupContribution,
    reminderStartupContribution,
    mcpStartupContribution,
  ]),
  resetDataActionProvider.overrideWith(
    (ref) =>
        () => desktopWindow.exitBarrier.runReset(() => resetAllData(ref)),
  ),
  themeBuilderProvider.overrideWithValue(
    ThemeBuilder(density: const MuiDensity.pointer()),
  ),
  httpClientProvider.overrideWith(
    (ref) =>
        RustHttpClient(onError: (message) => toast.error(message: message)),
  ),
  notificationPermissionProvider.overrideWith(
    (ref) => DesktopNotificationPermission(),
  ),
  reminderNotificationsProvider.overrideWithValue(
    const DesktopReminderNotifications(),
  ),
  filePickerProvider.overrideWith(
    (ref) => NativeFilePicker(
      onImagesSkipped: (count) =>
          toast.info(message: l10n.desktop.imagesSkipped(count: count)),
    ),
  ),
  heifDecoderProvider.overrideWith(
    (ref) => PlatformHeifDecoder(
      onFailure: () => toast.error(message: l10n.desktop.conversionFailed),
    ),
  ),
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
  diaryShareHandlerProvider.overrideWithValue(shareDesktopDiary),
];

class DesktopNotificationPermission implements NotificationPermission {
  @override
  Future<bool> isEnabled() async => false;

  @override
  Future<bool> request() async => false;

  @override
  Future<void> openSettings() async {
    if (ServicesBinding.rootIsolateToken == null) return;
    final uri = Platform.isMacOS
        ? Uri.parse(
            'x-apple.systempreferences:com.apple.Notifications-Settings.extension',
          )
        : Platform.isWindows
        ? Uri.parse('ms-settings:notifications')
        : null;
    if (uri == null) return;
    try {
      await launchUrl(uri);
    } on Object {
      // Ignore missing platform plugin in test environments or custom shells.
    }
  }
}

class DesktopReminderNotifications implements ReminderNotifications {
  const DesktopReminderNotifications();

  @override
  void setTapHandler(VoidCallback? handler) {}

  @override
  Future<bool> consumeLaunchTap() async => false;

  @override
  Future<void> setSchedule(Object schedule) async {}

  @override
  Future<void> showTest(String title, String body, String channelName) async {}

  @override
  Future<bool> isChannelEnabled() async => false;
}
