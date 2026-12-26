import 'package:flutter/foundation.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_startup/moodiary_startup.dart';

import 'reminder_service.dart';

bool get _hasNativeReminders =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.windows;

final reminderStartupContribution = StartupContribution(
  onDataStart: (ref) async {
    if (!_hasNativeReminders) return;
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
    run: (_) async {
      if (_hasNativeReminders) await ReminderNotificationsApi().clear();
    },
  ),
);
