library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/calendar/calendar_page.dart';
import 'src/presentation/category/category_manager_page.dart';
import 'src/presentation/detail/diary_page.dart';
import 'src/presentation/graph/diary_ego_graph_page.dart';
import 'src/presentation/graph/diary_graph_page.dart';
import 'src/presentation/manager/diary_manager_page.dart';
import 'src/presentation/map/map_page.dart';
import 'src/presentation/mood_insights/mood_insights_page.dart';
import 'src/presentation/place/place_manager_page.dart';
import 'src/presentation/recycle/recycle_page.dart';
import 'src/presentation/search/search_page.dart';
import 'src/presentation/tag/tag_manager_page.dart';

export 'src/application/diary_meta_references.dart';
export 'src/application/search_controller.dart';
export 'src/presentation/calendar/calendar_page.dart';
export 'src/presentation/category/category_manager_page.dart';
export 'src/presentation/controllers/dashboard_controller.dart';
export 'src/presentation/controllers/diary_controller.dart';
export 'src/presentation/controllers/diary_filter.dart';
export 'src/presentation/controllers/diary_selection.dart';
export 'src/presentation/controllers/mood_insights_controller.dart';
export 'src/presentation/desktop_organizer.dart';
export 'src/presentation/detail/diary_page.dart';
export 'src/presentation/graph/diary_graph_page.dart';
export 'src/presentation/manager/recycle_action.dart';
export 'src/presentation/map/map_tile_source.dart';
export 'src/presentation/mood_insights/mood_insights_page.dart';
export 'src/presentation/place/place_manager_page.dart';
export 'src/presentation/recycle/recycle_page.dart';
export 'src/presentation/tag/tag_manager_page.dart';
export 'src/presentation/widget/category_drawer.dart';
export 'src/presentation/widget/feed_view.dart';
export 'src/presentation/widget/timeline_view.dart';
export 'src/presentation/widget/view_mode_sheet.dart';

List<RouteBase> diaryRoutes() => [
  moodiaryRoute(
    path: MoodInsightsRoute.path,
    builder: (_, state) => MoodInsightsPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: NewDiaryRoute.path,
    allowSnapshotting: false,
    builder: (_, state) => DiaryPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: DiaryRoute.path,
    allowSnapshotting: false,
    builder: (_, state) => DiaryPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: DiarySearchRoute.path,
    builder: (_, _) => const DiarySearchPage(),
  ),
  moodiaryRoute(
    path: RecycleRoute.path,
    builder: (_, _) => const RecyclePage(),
  ),
  moodiaryRoute(
    path: CategoryManagerRoute.path,
    builder: (_, _) => const CategoryManagerPage(),
  ),
  moodiaryRoute(
    path: TagManagerRoute.path,
    builder: (_, state) => TagManagerPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: PlaceManagerRoute.path,
    builder: (_, _) => const PlaceManagerPage(),
  ),
  moodiaryRoute(path: MapRoute.path, builder: (_, _) => const MapPage()),
  moodiaryRoute(
    path: CalendarRoute.path,
    builder: (_, _) => const CalendarPage(),
  ),
  moodiaryRoute(
    path: DiaryManagerRoute.path,
    builder: (_, _) => const DiaryManagerPage(),
  ),
  moodiaryRoute(
    path: DiaryGraphRoute.path,
    builder: (_, state) => state.params['diary_id'] == null
        ? const DiaryGraphPage()
        : DiaryEgoGraphPage.fromRoute(state),
  ),
];
