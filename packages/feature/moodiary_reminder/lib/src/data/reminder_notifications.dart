import 'dart:ui' show VoidCallback;

import 'package:moodiary_native/moodiary_native.dart';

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
