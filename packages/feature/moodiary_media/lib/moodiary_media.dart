library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/mobile_media_detail_page.dart';
import 'src/presentation/mobile_media_page.dart';

export 'src/application/image_optimizer.dart';
export 'src/application/media_controller.dart';
export 'src/presentation/desktop_media_page.dart';
export 'src/presentation/image_optimize_dialog.dart';
export 'src/presentation/media_video_viewer.dart';
export 'src/presentation/mobile_media_page.dart';

List<RouteBase> mediaRoutes() => [
  moodiaryRoute(
    path: MediaDetailRoute.path,
    builder: (_, state) => MobileMediaDetailPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: MediaRoute.path,
    builder: (_, state) => MobileMediaPage.fromRoute(state),
  ),
];
