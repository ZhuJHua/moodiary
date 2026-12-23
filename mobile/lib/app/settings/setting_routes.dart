import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_mobile/app/settings/presentation/about_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/setting_page.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

List<RouteBase> settingRoutes() => [
  moodiaryRoute(
    path: StorageRoute.path,
    builder: (_, _) => const MobileStoragePage(),
  ),
  moodiaryRoute(
    path: SettingRoute.path,
    builder: (_, _) => const SettingPage(),
  ),
  moodiaryRoute(
    path: DiarySettingRoute.path,
    builder: (_, _) => const MobileDiarySettingPage(),
  ),
  moodiaryRoute(
    path: FontRoute.path,
    builder: (_, _) => const MobileFontPage(),
  ),
  moodiaryRoute(
    path: AccentRoute.path,
    builder: (_, _) => const MobileAccentPage(),
  ),
  moodiaryRoute(
    path: ServicesRoute.path,
    builder: (_, _) => const MobileServicesPage(),
  ),
  moodiaryRoute(path: AboutRoute.path, builder: (_, _) => const AboutPage()),
  moodiaryRoute(
    path: LicensesRoute.path,
    builder: (_, state) => MobileLicenseListPage.fromRoute(state),
  ),
];
