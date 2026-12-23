library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/calendar/mobile_calendar_page.dart';
import 'src/presentation/category/mobile_category_manager_page.dart';
import 'src/presentation/detail/mobile_diary_page.dart';
import 'src/presentation/graph/mobile_diary_ego_graph_page.dart';
import 'src/presentation/graph/mobile_diary_graph_page.dart';
import 'src/presentation/manager/mobile_diary_manager_page.dart';
import 'src/presentation/map/mobile_map_page.dart';
import 'src/presentation/mood_insights/mobile_mood_insights_page.dart';
import 'src/presentation/place/mobile_place_manager_page.dart';
import 'src/presentation/recycle/mobile_recycle_page.dart';
import 'src/presentation/search/mobile_search_page.dart';
import 'src/presentation/tag/mobile_tag_manager_page.dart';

export 'src/application/diary_meta_references.dart';
export 'src/application/search_controller.dart';
export 'src/presentation/calendar/desktop_calendar_page.dart';
export 'src/presentation/calendar/mobile_calendar_page.dart';
export 'src/presentation/category/desktop_category_page.dart';
export 'src/presentation/category/mobile_category_manager_page.dart';
export 'src/presentation/controllers/dashboard_controller.dart';
export 'src/presentation/controllers/diary_controller.dart';
export 'src/presentation/controllers/diary_filter.dart';
export 'src/presentation/controllers/diary_selection.dart';
export 'src/presentation/detail/desktop_diary_page.dart';
export 'src/presentation/detail/diary_edit_session.dart';
export 'src/presentation/detail/diary_metadata_controller.dart';
export 'src/presentation/detail/mobile_diary_page.dart';
export 'src/presentation/graph/desktop_diary_graph_page.dart';
export 'src/presentation/graph/mobile_diary_graph_page.dart';
export 'src/presentation/home/mobile_category_drawer.dart';
export 'src/presentation/home/mobile_diary_feed_view.dart';
export 'src/presentation/home/mobile_diary_timeline_view.dart';
export 'src/presentation/home/mobile_view_mode_sheet.dart';
export 'src/presentation/manager/recycle_action.dart';
export 'src/presentation/mood_insights/desktop_mood_insights_page.dart';
export 'src/presentation/mood_insights/mobile_mood_insights_page.dart';
export 'src/presentation/mood_insights/mood_insights_controller.dart';
export 'src/presentation/organizer/desktop_organizer.dart'
    hide DesktopOrganizerPage, DesktopOrganizerState;
export 'src/presentation/place/desktop_place_page.dart';
export 'src/presentation/place/mobile_place_manager_page.dart';
export 'src/presentation/recycle/desktop_recycle_page.dart';
export 'src/presentation/recycle/mobile_recycle_page.dart';
export 'src/presentation/search/desktop_search_page.dart';
export 'src/presentation/tag/desktop_tag_page.dart';
export 'src/presentation/tag/mobile_tag_manager_page.dart';
export 'src/presentation/workspace/desktop_copy_diary_text.dart';
export 'src/presentation/workspace/desktop_diary_host_scope.dart';
export 'src/presentation/workspace/desktop_diary_preview.dart';
export 'src/presentation/workspace/desktop_diary_workspace.dart';
export 'src/presentation/workspace/desktop_editor_pane.dart';
export 'src/presentation/workspace/diary_list_row.dart';

List<RouteBase> diaryRoutes() => [
  moodiaryRoute(
    path: MoodInsightsRoute.path,
    builder: (_, state) => MobileMoodInsightsPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: NewDiaryRoute.path,
    allowSnapshotting: false,
    builder: (_, state) => MobileDiaryPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: DiaryRoute.path,
    allowSnapshotting: false,
    builder: (_, state) => MobileDiaryPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: DiarySearchRoute.path,
    builder: (_, _) => const MobileSearchPage(),
  ),
  moodiaryRoute(
    path: RecycleRoute.path,
    builder: (_, _) => const MobileRecyclePage(),
  ),
  moodiaryRoute(
    path: CategoryManagerRoute.path,
    builder: (_, _) => const MobileCategoryManagerPage(),
  ),
  moodiaryRoute(
    path: TagManagerRoute.path,
    builder: (_, state) => MobileTagManagerPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: PlaceManagerRoute.path,
    builder: (_, _) => const MobilePlaceManagerPage(),
  ),
  moodiaryRoute(path: MapRoute.path, builder: (_, _) => const MobileMapPage()),
  moodiaryRoute(
    path: CalendarRoute.path,
    builder: (_, _) => const MobileCalendarPage(),
  ),
  moodiaryRoute(
    path: DiaryManagerRoute.path,
    builder: (_, _) => const MobileDiaryManagerPage(),
  ),
  moodiaryRoute(
    path: DiaryGraphRoute.path,
    builder: (_, state) => state.params['diary_id'] == null
        ? const MobileDiaryGraphPage()
        : MobileDiaryEgoGraphPage.fromRoute(state),
  ),
];
