import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_desktop/app/shell/desktop_lock_view.dart';
import 'package:moodiary_desktop/app/shell/desktop_shell.dart';
import 'package:moodiary_desktop/app/shell/migration_page.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart' show editorRoutes;
import 'package:moodiary_export/moodiary_export.dart' show exportRoutes;
import 'package:moodiary_mcp/moodiary_mcp.dart' show mcpRoutes;
import 'package:moodiary_media/moodiary_media.dart' show mediaRoutes;
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart' show createAppRouter;
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:moodiary_router/moodiary_router.dart';

part 'router.g.dart';

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) => createAppRouter(ref, [
  moodiaryRoute(
    path: DiaryHomeRoute.path,
    builder: (_, _) => const DesktopShell(),
  ),
  ...diaryRoutes(),
  ...mediaRoutes(),
  ...syncRoutes(),
  ...exportRoutes(),
  moodiaryRoute(
    path: LockRoute.path,
    builder: (_, state) => DesktopLockPage.fromRoute(state),
  ),
  ...editorRoutes(),
  ...mcpRoutes(),
  ...assistantRoutes(),
], migrationBuilder: (_, view) => DesktopMigrationPage(view: view));
