import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/di/app_startup.dart';
import 'package:moodiary_desktop/app/di/overrides.dart';
import 'package:moodiary_desktop/app/shell/diary_export.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_theme/moodiary_theme.dart';

class _LocalArchive extends Fake implements LocalArchive {}

void main() {
  test('desktop composition root binds all required ports', () async {
    final root = Directory.systemTemp.createTempSync('desktop-ports-');
    addTearDown(() => root.delete(recursive: true));
    PlatformService.resetForTesting();
    addTearDown(PlatformService.resetForTesting);
    PlatformService.get()
      ..applicationSupportDirectory = Directory('${root.path}/support')
      ..applicationCacheDirectory = Directory('${root.path}/cache');
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        ...buildDesktopPortOverrides(),
        localArchiveProvider.overrideWithValue(_LocalArchive()),
      ],
    );

    expect(container.read(startupContributionsProvider), [
      desktopStartupContribution,
      syncStartupContribution,
      reminderStartupContribution,
      mcpStartupContribution,
    ]);
    expect(
      container.read(themeBuilderProvider).density,
      const MuiDensity.pointer(),
    );
    final permission = container.read(notificationPermissionProvider);
    expect(await permission.isEnabled(), isFalse);
    expect(await permission.request(), isFalse);
    await permission.openSettings();
    expect(await container.read(filePickerProvider).takePhoto(), isNull);
    expect(container.read(httpClientProvider), isA<RustHttpClient>());
    expect(
      container.read(notificationPermissionProvider),
      isA<DesktopNotificationPermission>(),
    );
    final notifications = container.read(reminderNotificationsProvider);
    expect(notifications, isA<DesktopReminderNotifications>());
    expect(await notifications.isChannelEnabled(), isFalse);
    expect(await notifications.consumeLaunchTap(), isFalse);
    expect(container.read(filePickerProvider), isA<NativeFilePicker>());
    expect(container.read(filePickerProvider).canTakePhoto, false);
    expect(container.read(heifDecoderProvider), isA<PlatformHeifDecoder>());
    expect(
      container.read(videoPlayerPortFactoryProvider),
      createVideoPlaybackPort,
    );
    expect(container.read(videoSurfaceBuilderProvider), buildVideoSurface);
    expect(container.read(videoAmbientPortFactoryProvider)(), isEmpty);
    expect(container.read(backupArchiveProvider), isA<SyncBackupArchive>());
    expect(
      container.read(legacyDataExporterProvider),
      isA<SyncLegacyDataExporter>(),
    );
    expect(container.read(diaryShareHandlerProvider), shareDesktopDiary);
  });
}
