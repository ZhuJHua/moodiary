library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/mobile_reminder_page.dart';

export 'src/application/reminder_service.dart' hide reminderNotificationCopy;
export 'src/application/reminder_startup.dart';
export 'src/data/reminder.dart'
    hide formatReminderTime, localReminderOccurrence;
export 'src/data/reminder_notifications.dart';
export 'src/presentation/desktop_reminder_edit_sheet.dart';
export 'src/presentation/desktop_reminder_settings_page.dart';
export 'src/presentation/mobile_reminder_edit_sheet.dart';
export 'src/presentation/mobile_reminder_page.dart';
export 'src/presentation/reminder_edit.dart';
export 'src/presentation/reminder_labels.dart';
export 'src/presentation/reminder_navigation.dart';
export 'src/presentation/reminder_permission.dart';

List<RouteBase> reminderRoutes() => [
  moodiaryRoute(
    path: ReminderRoute.path,
    builder: (_, state) => MobileReminderPage.fromRoute(state),
  ),
];
