library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/backup_sync_page.dart';
import 'src/presentation/lan_receive_page.dart';
import 'src/presentation/lan_send_page.dart';
import 'src/presentation/sync_console_page.dart';

export 'src/application/auto_sync_watcher.dart';
export 'src/application/sync_controller.dart';
export 'src/application/sync_operation_guard.dart';
export 'src/application/sync_runner.dart';
export 'src/application/sync_startup.dart';
export 'src/application/tombstone_gc.dart';
export 'src/application/user_key_controller.dart';
export 'src/data/archive_apply.dart';
export 'src/data/cloud_state.dart' show CloudKind, CloudState;
export 'src/data/impl/backup_archive_impl.dart';
export 'src/data/impl/legacy_data_exporter.dart';
export 'src/data/impl/local_archive.dart';
export 'src/data/incremental_engine.dart' hide IncrementalSyncEngine;
export 'src/data/model/sync_event.dart';
export 'src/data/model/sync_provider.dart';
export 'src/data/sync.dart';
export 'src/data/sync_cancellation_token.dart';
export 'src/data/sync_data_providers.dart';
export 'src/data/sync_exclusive.dart';
export 'src/data/sync_logger.dart';
export 'src/presentation/backup_sync_page.dart';
export 'src/presentation/manual_sync.dart';
export 'src/presentation/storage/storage_bar.dart';
export 'src/presentation/storage/storage_controller.dart';
export 'src/presentation/storage/storage_page.dart';
export 'src/presentation/storage/storage_palette.dart';
export 'src/presentation/sync_console_page.dart';
export 'src/presentation/widget/sync_labels.dart';
export 'src/presentation/widget/sync_status_button.dart';

List<RouteBase> desktopSyncRoutes() => [
  moodiaryRoute(
    path: BackupSyncRoute.path,
    builder: (_, _) => const DesktopBackupSyncPage(),
  ),
  moodiaryRoute(
    path: SyncLogRoute.path,
    builder: (_, _) => const DesktopSyncLogPage(),
  ),
  moodiaryRoute(
    path: LanSendRoute.path,
    builder: (_, _) => const DesktopLanSendPage(),
  ),
  moodiaryRoute(
    path: LanReceiveRoute.path,
    builder: (_, _) => const DesktopLanReceivePage(),
  ),
];

List<RouteBase> syncRoutes() => [
  moodiaryRoute(
    path: BackupSyncRoute.path,
    builder: (_, _) => const BackupSyncPage(),
  ),
  moodiaryRoute(
    path: SyncLogRoute.path,
    builder: (_, _) => const SyncConsolePage(),
  ),
  moodiaryRoute(
    path: LanSendRoute.path,
    builder: (_, _) => const LanSendPage(),
  ),
  moodiaryRoute(
    path: LanReceiveRoute.path,
    builder: (_, _) => const LanReceivePage(),
  ),
];
