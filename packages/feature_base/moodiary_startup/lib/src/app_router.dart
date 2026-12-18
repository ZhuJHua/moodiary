import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'bootstrap.dart';
import 'route_error_page.dart';

GoRouter createAppRouter(
  Ref ref,
  List<RouteBase> routes, {
  MigrationViewBuilder? migrationBuilder,
}) {
  final router = GoRouter(
    routes: [
      ...routes,
      ...migrationRoutes(
        viewBuilder: migrationBuilder,
        resumeStartup: () => resumeDataStartup(ref),
      ),
    ],
    initialLocation: ref.read(appLockEnabledProvider)
        ? LockRoute.path
        : DiaryHomeRoute.path,
    observers: [
      MBlockingTaskObserver(
        coversTasks: (route) => route.settings.name == LockRoute.path,
      ),
      moodiaryRouteObserver,
    ],
    redirect: (_, state) =>
        ref.read(migrationGateProvider).canEnterHome ||
            isGateRoute(state.matchedLocation)
        ? null
        : EditorMigrationRoute.path,
    errorPageBuilder: (_, state) => moodiaryPage(
      state,
      builder: (_, state) => RouteErrorPage(uri: state.uri, error: state.error),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
}
