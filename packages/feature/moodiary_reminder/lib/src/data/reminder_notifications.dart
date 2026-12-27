import 'dart:async';
import 'dart:ui' show VoidCallback;

import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_native/moodiary_native.dart';

import 'reminder.dart';

typedef ReminderSlotEntry = ({
  int id,
  int hour,
  int minute,
  List<int> weekdays,
  String title,
  String body,
});

List<ReminderSlotEntry> unpackReminderSlots(Object schedule) {
  if (schedule is! ReminderSchedule) return const [];
  return [
    for (final slot in schedule.slots)
      (
        id: slot.id,
        hour: slot.hour,
        minute: slot.minute,
        weekdays: slot.weekdays.cast<int>(),
        title: slot.title,
        body: slot.body,
      ),
  ];
}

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
class InProcessReminderNotifications implements ReminderNotifications {
  InProcessReminderNotifications(
    this._inner, {
    DateTime Function()? now,
    Timer Function(Duration, VoidCallback)? createTimer,
  }) : _now = now ?? DateTime.now,
       _createTimer = createTimer ?? Timer.new;

  static const _maxTick = Duration(minutes: 1);
  static const _wakeGrace = Duration(minutes: 5);

  final ReminderNotifications _inner;
  final DateTime Function() _now;
  final Timer Function(Duration, VoidCallback) _createTimer;

  ReminderSchedule? _schedule;
  Timer? _timer;
  DateTime? _targetAt;
  ReminderSlot? _targetSlot;
  bool _disposed = false;

  @override
  void setTapHandler(VoidCallback? handler) => _inner.setTapHandler(handler);

  @override
  Future<bool> consumeLaunchTap() => _inner.consumeLaunchTap();

  @override
  Future<void> setSchedule(ReminderSchedule schedule) async {
    _cancelTimer();
    _schedule = schedule;
    if (schedule.slots.isEmpty) {
      await _inner.setSchedule(schedule);
      return;
    }
    _arm(_now());
  }

  @override
  Future<void> showTest(String title, String body, String channelName) =>
      _inner.showTest(title, body, channelName);

  @override
  Future<bool> isChannelEnabled() => _inner.isChannelEnabled();

  void dispose() {
    _disposed = true;
    _cancelTimer();
    _schedule = null;
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
    _targetAt = null;
    _targetSlot = null;
  }

  void _arm(DateTime after) {
    _cancelTimer();
    final schedule = _schedule;
    if (_disposed || schedule == null || schedule.slots.isEmpty) return;
    DateTime? earliest;
    ReminderSlot? chosen;
    for (var offset = -1; offset <= 7; offset++) {
      final date = DateTime.utc(after.year, after.month, after.day + offset);
      for (final slot in schedule.slots) {
        if (!slot.weekdays.contains(date.weekday)) continue;
        final at = localReminderOccurrence(date, slot.hour, slot.minute);
        if (at.isAfter(after) && (earliest == null || at.isBefore(earliest))) {
          earliest = at;
          chosen = slot;
        }
      }
    }
    if (earliest == null || chosen == null) return;
    _targetAt = earliest;
    _targetSlot = chosen;
    _scheduleTick();
  }

  void _scheduleTick() {
    final target = _targetAt;
    if (_disposed || target == null) return;
    final remaining = target.difference(_now());
    final delay = remaining <= Duration.zero
        ? Duration.zero
        : remaining > _maxTick
        ? _maxTick
        : remaining;
    _timer = _createTimer(delay, _onTick);
  }

  void _onTick() {
    _timer = null;
    final target = _targetAt;
    final slot = _targetSlot;
    final schedule = _schedule;
    if (_disposed || target == null || slot == null || schedule == null) return;
    final current = _now();
    if (current.isBefore(target)) {
      _scheduleTick();
      return;
    }
    final missed = current.difference(target);
    _arm(current.isAfter(target) ? current : target);
    if (missed <= _wakeGrace) {
      unawaited(
        _inner.showTest(slot.title, slot.body, schedule.channelName).catchError(
          (Object error, StackTrace stack) {
            logger.e(
              'In-process reminder notification failed',
              error: error,
              stackTrace: stack,
            );
          },
        ),
      );
    }
  }
}
