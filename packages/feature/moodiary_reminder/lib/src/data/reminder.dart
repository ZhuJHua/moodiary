import 'dart:convert';

import 'package:flutter/foundation.dart';

@internal
String formatReminderTime(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// The first occurrence after [after]. [weekdays] must not be empty.
@internal
DateTime nextReminderOccurrence(
  DateTime after,
  int hour,
  int minute,
  Iterable<int> weekdays,
) {
  for (var offset = -1; ; offset++) {
    final date = DateTime.utc(after.year, after.month, after.day + offset);
    if (!weekdays.contains(date.weekday)) continue;
    final at = _localOccurrence(date, hour, minute);
    if (at.isAfter(after)) return at;
  }
}

DateTime _localOccurrence(DateTime date, int hour, int minute) {
  final wallTime = DateTime.utc(date.year, date.month, date.day, hour, minute);
  final precedingOffset = wallTime
      .subtract(const Duration(days: 1))
      .toLocal()
      .timeZoneOffset;
  final first = wallTime.subtract(precedingOffset).toLocal();
  if (first.timeZoneOffset == precedingOffset) return first;
  final adjusted = wallTime.subtract(first.timeZoneOffset).toLocal();
  return adjusted.timeZoneOffset == first.timeZoneOffset ? adjusted : first;
}

class Reminder {
  Reminder({
    required this.id,
    required this.hour,
    required this.minute,
    required Set<int> weekdays,
    this.enabled = true,
  }) : weekdays = Set.unmodifiable(weekdays) {
    if (id < 1 ||
        id > maxCount ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59 ||
        weekdays.isEmpty ||
        weekdays.any((day) => day < 1 || day > 7)) {
      throw const FormatException('Invalid reminder');
    }
  }

  static const maxCount = 5;

  final int id;
  final int hour;
  final int minute;
  final Set<int> weekdays;
  final bool enabled;

  String get time => formatReminderTime(hour, minute);

  Reminder withEnabled(bool value) => Reminder(
    id: id,
    hour: hour,
    minute: minute,
    weekdays: weekdays,
    enabled: value,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'hour': hour,
    'minute': minute,
    'weekdays': weekdays.toList()..sort(),
    'enabled': enabled,
  };

  static List<Reminder> decode(String source) {
    try {
      final rows = jsonDecode(source) as List;
      final result = rows
          .map(
            (row) => Reminder(
              id: row['id'] as int,
              hour: row['hour'] as int,
              minute: row['minute'] as int,
              weekdays: (row['weekdays'] as List).cast<int>().toSet(),
              enabled: row['enabled'] as bool,
            ),
          )
          .toList();
      if (result.length > maxCount ||
          result.map((item) => item.id).toSet().length != result.length) {
        return const [];
      }
      return List.unmodifiable(result);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  static String encode(List<Reminder> reminders) =>
      jsonEncode(reminders.map((reminder) => reminder.toJson()).toList());
}
