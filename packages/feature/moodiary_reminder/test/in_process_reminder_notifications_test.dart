import 'dart:async';
import 'dart:ui' show VoidCallback;

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';

class _FakeTimer implements Timer {
  _FakeTimer(this.delay, this.callback);

  final Duration delay;
  final VoidCallback callback;
  bool cancelled = false;

  @override
  bool get isActive => !cancelled;

  @override
  int get tick => 0;

  @override
  void cancel() => cancelled = true;

  void fire() {
    if (cancelled) return;
    cancelled = true;
    callback();
  }
}

class _FakeInner implements ReminderNotifications {
  final clearedSchedules = <ReminderSchedule>[];
  final shown = <(String, String, String)>[];

  @override
  void setTapHandler(VoidCallback? handler) {}

  @override
  Future<bool> consumeLaunchTap() async => false;

  @override
  Future<void> setSchedule(ReminderSchedule schedule) async {
    clearedSchedules.add(schedule);
  }

  @override
  Future<void> showTest(String title, String body, String channelName) async {
    shown.add((title, body, channelName));
  }

  @override
  Future<bool> isChannelEnabled() async => true;
}

ReminderSchedule _schedule(List<ReminderSlot> slots) =>
    ReminderSchedule(slots: slots, channelName: 'Reminders');

void main() {
  late _FakeInner inner;
  late DateTime clock;
  late List<_FakeTimer> timers;
  late InProcessReminderNotifications notifications;

  setUp(() {
    inner = _FakeInner();
    clock = DateTime(2026, 11, 16, 20, 58, 30); // Monday
    timers = [];
    notifications = InProcessReminderNotifications(
      inner,
      now: () => clock,
      createTimer: (delay, callback) {
        final timer = _FakeTimer(delay, callback);
        timers.add(timer);
        return timer;
      },
    );
    addTearDown(notifications.dispose);
  });

  test('fires via capped ticks and re-arms for the next occurrence', () async {
    await notifications.setSchedule(
      _schedule([
        ReminderSlot(
          id: 1,
          hour: 21,
          minute: 0,
          weekdays: const [1, 2],
          title: 'Evening',
          body: 'Write today',
        ),
      ]),
    );
    expect(timers, hasLength(1));
    expect(timers.last.delay, const Duration(minutes: 1));

    clock = DateTime(2026, 11, 16, 20, 59, 30);
    timers.last.fire();
    expect(inner.shown, isEmpty);
    expect(timers.last.delay, const Duration(seconds: 30));

    clock = DateTime(2026, 11, 16, 21, 0);
    timers.last.fire();
    await Future<void>.delayed(Duration.zero);
    expect(inner.shown, [('Evening', 'Write today', 'Reminders')]);
    expect(timers.last.isActive, isTrue);
    expect(timers.last.delay, const Duration(minutes: 1));
  });

  test('fires within wake grace window and skips stale wake-ups', () async {
    await notifications.setSchedule(
      _schedule([
        ReminderSlot(
          id: 1,
          hour: 21,
          minute: 0,
          weekdays: const [1, 2],
          title: 'Evening',
          body: 'Write today',
        ),
      ]),
    );

    // Woke 2 minutes late -> still delivers.
    clock = DateTime(2026, 11, 16, 21, 2);
    timers.last.fire();
    await Future<void>.delayed(Duration.zero);
    expect(inner.shown, hasLength(1));

    // Woke 2 hours late the next day -> skips stale reminder.
    clock = DateTime(2026, 11, 17, 23, 0);
    timers.last.fire();
    await Future<void>.delayed(Duration.zero);
    expect(inner.shown, hasLength(1));
  });

  test('empty schedule cancels timer and clears active toast', () async {
    await notifications.setSchedule(
      _schedule([
        ReminderSlot(
          id: 1,
          hour: 21,
          minute: 0,
          weekdays: const [1],
          title: 'Evening',
          body: 'Write today',
        ),
      ]),
    );
    final active = timers.single;
    expect(active.isActive, isTrue);

    await notifications.setSchedule(_schedule(const []));
    expect(active.cancelled, isTrue);
    expect(inner.clearedSchedules, hasLength(1));
    expect(inner.clearedSchedules.single.slots, isEmpty);
  });
}
