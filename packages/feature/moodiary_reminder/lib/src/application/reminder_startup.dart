import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_startup/moodiary_startup.dart';

import 'reminder_service.dart';

final reminderStartupContribution = StartupContribution(
  onDataStart: (ref) async {
    try {
      await ref.read(reminderServiceProvider).initialize();
    } catch (error, stack) {
      logger.e(
        'Reminder initialization failed',
        error: error,
        stackTrace: stack,
      );
    }
  },
  onReset: (
    name: 'reminders.cancel',
    run: (_) => ReminderNotificationsApi().clear(),
  ),
);
