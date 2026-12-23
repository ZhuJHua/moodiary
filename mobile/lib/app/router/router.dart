import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart' show editorRoutes;
import 'package:moodiary_export/moodiary_export.dart' show exportRoutes;
import 'package:moodiary_lock/moodiary_lock.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart' show mcpRoutes;
import 'package:moodiary_media/moodiary_media.dart' show mediaRoutes;
import 'package:moodiary_migration/moodiary_migration.dart'
    show migrationRoutes;
import 'package:moodiary_mobile/app/settings/setting_routes.dart';
import 'package:moodiary_mobile/app/shell/root_shell.dart' show MobileRootShell;
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart'
    show createAppRouter, resumeDataStartup;
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:moodiary_router/moodiary_router.dart';

part 'router.g.dart';

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) => createAppRouter(ref, [
  moodiaryRoute(
    path: DiaryHomeRoute.path,
    builder: (_, _) => const MobileRootShell(),
  ),
  ...diaryRoutes(),
  ...mediaRoutes(),
  ...settingRoutes(),
  ...reminderRoutes(),
  ...syncRoutes(),
  ...exportRoutes(),
  ...lockRoutes(),
  ...editorRoutes(),
  ...mcpRoutes(),
  ...assistantRoutes(),
  ...migrationRoutes(resumeStartup: () => resumeDataStartup(ref)),
]);
