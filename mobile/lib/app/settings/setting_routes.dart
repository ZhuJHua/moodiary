import 'package:moodiary_mobile/app/settings/presentation/about_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/accent_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/diary_setting_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/font_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/license_list_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/services_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/setting_page.dart';
import 'package:moodiary_mobile/app/settings/storage/storage_page.dart';
import 'package:moodiary_router/moodiary_router.dart';

class StorageRoute extends MoodiaryRouteBase {
  static const String path = '/setting/storage';
  const StorageRoute() : super(path);
}

class FontRoute extends MoodiaryRouteBase {
  static const String path = '/setting/font';

  const FontRoute() : super(path);
}

class AccentRoute extends MoodiaryRouteBase {
  static const String path = '/setting/accent';

  const AccentRoute() : super(path);
}

class ServicesRoute extends MoodiaryRouteBase {
  static const String path = '/setting/services';

  const ServicesRoute() : super(path);
}

class AboutRoute extends MoodiaryRouteBase {
  static const String path = '/setting/about';

  const AboutRoute() : super(path);
}

class DiarySettingRoute extends MoodiaryRouteBase {
  static const String path = '/setting/diary_setting';

  const DiarySettingRoute() : super(path);
}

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
