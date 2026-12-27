import 'dart:async';
import 'dart:ui' show VoidCallback;

import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_native/moodiary_native.dart';

import 'reminder.dart';

abstract interface class ReminderNotifications {
  void setTapHandler(VoidCallback? handler);
  Future<bool> consumeLaunchTap();
  Future<void> setSchedule(ReminderSchedule schedule);
  Future<void> showTest(String title, String body, String channelName);
  Future<bool> isChannelEnabled();
}

class NativeReminderNotifications
    implements ReminderNotifications, ReminderNotificationsEvents {
  final _api = ReminderNotificationsApi();
  VoidCallback? _handler;

  @override
  void setTapHandler(VoidCallback? handler) {
    _handler = handler;
    ReminderNotificationsEvents.setUp(handler == null ? null : this);
  }

  @override
  void onTap() => _handler?.call();

  @override
  Future<bool> consumeLaunchTap() => _api.consumeLaunchTap();

  @override
  Future<void> setSchedule(ReminderSchedule schedule) =>
      _api.setSchedule(schedule);

  @override
  Future<void> showTest(String title, String body, String channelName) =>
      _api.showTest(title, body, channelName);

  @override
  Future<bool> isChannelEnabled() => _api.isChannelEnabled();
}

/// Fires reminders in-process while the app is running (Windows).
class InProcessReminderNotifications extends NativeReminderNotifications {
  // Timers drift across sleep and clock changes, so re-check every minute.
  static const _maxTick = Duration(minutes: 1);
  static const _wakeGrace = Duration(minutes: 5);

  Timer? _timer;

  @override
  Future<void> setSchedule(ReminderSchedule schedule) async {
    final armed = _timer != null;
    dispose();
    if (schedule.slots.isEmpty) {
      if (armed) await super.setSchedule(schedule);
      return;
    }
    _arm(schedule, DateTime.now());
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }

  void _arm(ReminderSchedule schedule, DateTime after) {
    final (at, slot) = [
      for (final slot in schedule.slots)
        (
          nextReminderOccurrence(after, slot.hour, slot.minute, slot.weekdays),
          slot,
        ),
    ].reduce((a, b) => b.$1.isBefore(a.$1) ? b : a);
    _wait(schedule, slot, at);
  }

  void _wait(ReminderSchedule schedule, ReminderSlot slot, DateTime at) {
    final remaining = at.difference(DateTime.now());
    _timer = Timer(remaining > _maxTick ? _maxTick : remaining, () {
      final now = DateTime.now();
      if (now.isBefore(at)) return _wait(schedule, slot, at);
      _arm(schedule, now);
      if (now.difference(at) <= _wakeGrace) {
        unawaited(_show(slot, schedule.channelName));
      }
    });
  }

  Future<void> _show(ReminderSlot slot, String channelName) async {
    try {
      await showTest(slot.title, slot.body, channelName);
    } catch (error, stack) {
      logger.e('Reminder toast failed', error: error, stackTrace: stack);
    }
  }
}
