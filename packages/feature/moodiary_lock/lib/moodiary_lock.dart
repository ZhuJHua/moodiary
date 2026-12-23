library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/mobile_lock_page.dart';

export 'src/presentation/app_lock_observer.dart';
export 'src/presentation/desktop_idle_lock.dart';
export 'src/presentation/desktop_lock_page.dart';
export 'src/presentation/desktop_privacy_settings_page.dart';
export 'src/presentation/mobile_lock_page.dart';
export 'src/presentation/widget/mobile_app_lock_tile.dart';
export 'src/presentation/widget/set_password_sheet.dart';

List<RouteBase> lockRoutes() => [
  moodiaryRoute(
    path: LockRoute.path,
    builder: (_, state) => MobileLockPage.fromRoute(state),
  ),
];
