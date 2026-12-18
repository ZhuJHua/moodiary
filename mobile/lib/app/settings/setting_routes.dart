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
    builder: (_, _) => const StoragePage(),
  ),
  moodiaryRoute(
    path: SettingRoute.path,
    builder: (_, _) => const SettingPage(),
  ),
  moodiaryRoute(
    path: DiarySettingRoute.path,
    builder: (_, _) => const DiarySettingPage(),
  ),
  moodiaryRoute(path: FontRoute.path, builder: (_, _) => const FontPage()),
  moodiaryRoute(path: AccentRoute.path, builder: (_, _) => const AccentPage()),
  moodiaryRoute(
    path: ServicesRoute.path,
    builder: (_, _) => const ServicesPage(),
  ),
  moodiaryRoute(path: AboutRoute.path, builder: (_, _) => const AboutPage()),
  moodiaryRoute(
    path: LicensesRoute.path,
    builder: (_, state) => LicenseListPage.fromRoute(state),
  ),
];
