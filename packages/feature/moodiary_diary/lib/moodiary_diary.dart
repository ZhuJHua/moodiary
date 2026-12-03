library;

import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';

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

export 'src/presentation/controllers/dashboard_controller.dart';
export 'src/presentation/controllers/diary_controller.dart';
export 'src/presentation/controllers/diary_filter.dart';
export 'src/presentation/controllers/diary_selection.dart';
export 'src/presentation/controllers/home_diary_controller.dart';
export 'src/presentation/controllers/home_reading_state.dart';
export 'src/presentation/controllers/mood_insights_controller.dart';
export 'src/presentation/map/map_tile_source.dart';
export 'src/presentation/widget/category_drawer.dart';
export 'src/presentation/widget/diary_page_scroll.dart'
    hide DiaryPageView, DiaryPageScroll;
export 'src/presentation/widget/feed_view.dart';
export 'src/presentation/widget/timeline_view.dart';
export 'src/presentation/widget/view_mode_sheet.dart';

MaterialPage<void> _diaryPage(GoRouterState state) => MaterialPage<void>(
  key: state.pageKey,
  name: state.name ?? state.path,
  arguments: <String, String>{
    ...state.pathParameters,
    ...state.uri.queryParameters,
  },
  restorationId: state.pageKey.value,
  allowSnapshotting: false,
  child: DiaryPage.fromRoute(state),
);

List<RouteBase> diaryRoutes() => [
  GoRoute(
    path: MoodInsightsRoute.path,
    builder: (_, state) => MoodInsightsPage.fromRoute(state),
  ),
  GoRoute(
    path: NewDiaryRoute.path,
    pageBuilder: (_, state) => _diaryPage(state),
  ),
  GoRoute(path: DiaryRoute.path, pageBuilder: (_, state) => _diaryPage(state)),
  GoRoute(
    path: DiarySearchRoute.path,
    builder: (_, _) => const DiarySearchPage(),
  ),
  GoRoute(path: RecycleRoute.path, builder: (_, _) => const RecyclePage()),
  GoRoute(
    path: CategoryManagerRoute.path,
    builder: (_, _) => const CategoryManagerPage(),
  ),
  GoRoute(
    path: TagManagerRoute.path,
    builder: (_, state) => TagManagerPage.fromRoute(state),
  ),
  GoRoute(
    path: PlaceManagerRoute.path,
    builder: (_, _) => const PlaceManagerPage(),
  ),
  GoRoute(path: MapRoute.path, builder: (_, _) => const MapPage()),
  GoRoute(path: CalendarRoute.path, builder: (_, _) => const CalendarPage()),
  GoRoute(
    path: DiaryManagerRoute.path,
    builder: (_, _) => const DiaryManagerPage(),
  ),
  GoRoute(
    path: DiaryGraphRoute.path,
    builder: (_, state) => state.params['diary_id'] == null
        ? const DiaryGraphPage()
        : DiaryEgoGraphPage.fromRoute(state),
  ),
];
