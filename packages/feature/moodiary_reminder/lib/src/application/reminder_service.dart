import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:synchronized/synchronized.dart';

import '../data/reminder.dart';
import '../data/reminder_notifications.dart';

part 'reminder_service.g.dart';

typedef ReminderState = ({
  List<Reminder> reminders,
  bool enabled,
  ReminderTapAction tapAction,
  bool notificationsEnabled,
  DateTime? next,
  DateTime now,
});

@Riverpod(keepAlive: true)
ReminderNotifications reminderNotifications(Ref ref) =>
    NativeReminderNotifications();

@Riverpod(keepAlive: true)
ReminderService reminderService(Ref ref) {
  final service = ReminderService(
    ref.watch(reminderNotificationsProvider),
    ref.watch(notificationPermissionProvider),
  );
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
}

@Riverpod(keepAlive: true)
ReminderState reminderState(Ref ref) {
  final service = ref.watch(reminderServiceProvider);
  final sub = service._changes.stream.listen((_) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
  return (
    reminders: List.unmodifiable(service.reminders),
    enabled: service.enabled,
    tapAction: service.tapAction,
    notificationsEnabled: service.notificationsEnabled,
    next: service.next,
    now: service.now,
  );
}

enum ReminderTapAction { openApp, newDiary }

@internal
({String title, String body}) reminderNotificationCopy(
  Translations l10n,
  int hour,
) => switch (hour) {
  >= 5 && < 11 => (
    title: l10n.reminder.copy.morning.title,
    body: l10n.reminder.copy.morning.body,
  ),
  >= 11 && < 14 => (
    title: l10n.reminder.copy.noon.title,
    body: l10n.reminder.copy.noon.body,
  ),
  >= 14 && < 18 => (
    title: l10n.reminder.copy.afternoon.title,
    body: l10n.reminder.copy.afternoon.body,
  ),
  >= 18 && < 23 => (
    title: l10n.reminder.copy.evening.title,
    body: l10n.reminder.copy.evening.body,
  ),
  _ => (
    title: l10n.reminder.copy.night.title,
    body: l10n.reminder.copy.night.body,
  ),
};

class ReminderService {
  ReminderService(this._notifications, this.permission);
  final _changes = StreamController<void>.broadcast(sync: true);

  final ReminderNotifications _notifications;
  final NotificationPermission permission;
  final _taps = StreamController<void>.broadcast();
  final _lock = Lock();
  StreamSubscription<void>? _locale;
  List<Reminder>? _reminders;
  Future<void>? _initialization;
  AppLifecycleListener? _lifecycle;
  Timer? _debounce;
  bool _disposed = false;
  int _pendingTaps = 0;
  bool get launchedFromNotification => _pendingTaps > 0;

  bool consumeTap() {
    if (_pendingTaps == 0) return false;
    _pendingTaps--;
    return true;
  }

  bool _notificationsEnabled = true;

  Stream<void> get taps => _taps.stream;
  List<Reminder> get reminders =>
      _reminders ??= Reminder.decode(MoodiaryKVs.reminders.get()!);
  bool get notificationsEnabled => _notificationsEnabled;
  bool get enabled => MoodiaryKVs.reminderEnabled.get()!;
  ReminderTapAction get tapAction =>
      MoodiaryKVs.reminderTapAction.get() == ReminderTapAction.newDiary.name
      ? ReminderTapAction.newDiary
      : ReminderTapAction.openApp;
  DateTime get now => DateTime.now();

  DateTime? get next {
    if (!enabled) return null;
    final reference = now;
    DateTime? earliest;
    for (var offset = -1; offset <= 7; offset++) {
      final date = DateTime.utc(
        reference.year,
        reference.month,
        reference.day + offset,
      );
      for (final reminder in reminders) {
        if (!reminder.enabled || !reminder.weekdays.contains(date.weekday)) {
          continue;
        }
        final at = _localOccurrence(date, reminder.hour, reminder.minute);
        if (at.isAfter(reference) &&
            (earliest == null || at.isBefore(earliest))) {
          earliest = at;
        }
      }
    }
    return earliest;
  }

  static DateTime _localOccurrence(DateTime date, int hour, int minute) {
    final wallTime = DateTime.utc(
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
    final precedingOffset = wallTime
        .subtract(const Duration(days: 1))
        .toLocal()
        .timeZoneOffset;
    final first = wallTime.subtract(precedingOffset).toLocal();
    if (first.timeZoneOffset == precedingOffset) return first;
    final adjusted = wallTime.subtract(first.timeZoneOffset).toLocal();
    return adjusted.timeZoneOffset == first.timeZoneOffset ? adjusted : first;
  }

  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    _notifications.setTapHandler(_onTap);
    if (await _notifications.consumeLaunchTap()) _onTap();
    if (_disposed) return;
    MoodiaryKVs.reminders.getNotifier().addListener(_remindersChanged);
    MoodiaryKVs.reminderEnabled.getNotifier().addListener(_changed);
    _locale = LocaleSettings.getLocaleStream().listen((_) => _refresh());
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    await _onResume();
  }

  void _onTap() {
    if (_disposed) return;
    _pendingTaps++;
    _taps.add(null);
  }

  Future<void> _onResume() async {
    try {
      await _checkPermission(refreshOnGrant: false);
    } catch (error, stack) {
      logger.e(
        'Reminder permission check failed',
        error: error,
        stackTrace: stack,
      );
    }
    _refresh();
  }

  void _remindersChanged() {
    _reminders = null;
    _changed();
  }

  void _changed() {
    if (_disposed) return;
    _changes.add(null);
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    if (_disposed) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _refresh);
  }

  void _refresh() {
    if (_disposed) return;
    unawaited(
      reconcile().catchError((Object error, StackTrace stack) {
        logger.e(
          'Reminder reconciliation failed',
          error: error,
          stackTrace: stack,
        );
      }),
    );
  }

  Future<void> reconcile() => _lock.synchronized(_reconcile);

  Future<void> _reconcile() async {
    if (_disposed) return;
    await _notifications.setSchedule(
      ReminderSchedule(
        channelName: l10n.reminder.channelName,
        slots: [
          if (enabled)
            for (final reminder in reminders)
              if (reminder.enabled) _slot(reminder),
        ],
      ),
    );
    if (!_disposed) _changes.add(null);
  }

  ReminderSlot _slot(Reminder reminder) {
    final copy = reminderNotificationCopy(l10n, reminder.hour);
    return ReminderSlot(
      id: reminder.id,
      hour: reminder.hour,
      minute: reminder.minute,
      weekdays: reminder.weekdays.toList()..sort(),
      title: copy.title,
      body: copy.body,
    );
  }

  Future<void> save(Reminder reminder) async {
    final items = reminders;
    final updated = [...items.where((item) => item.id != reminder.id), reminder]
      ..sort((first, second) => first.id.compareTo(second.id));
    await _write(() => MoodiaryKVs.reminders.set(Reminder.encode(updated)));
  }

  Future<void> remove(int id) async {
    final remaining = reminders.where((item) => item.id != id).toList();
    await _write(() {
      MoodiaryKVs.reminders.set(Reminder.encode(remaining));
      if (remaining.isEmpty) MoodiaryKVs.reminderEnabled.set(false);
    });
  }

  Future<void> setEnabled(bool value) =>
      _write(() => MoodiaryKVs.reminderEnabled.set(value));

  Future<void> _write(VoidCallback write) async {
    write();
    _reminders = null;
    _debounce?.cancel();
    await reconcile();
  }

  void setTapAction(ReminderTapAction value) {
    MoodiaryKVs.reminderTapAction.set(value.name);
    if (!_disposed) _changes.add(null);
  }

  Future<void> sendTest() async {
    final copy = reminderNotificationCopy(l10n, now.hour);
    await _notifications.showTest(
      copy.title,
      copy.body,
      l10n.reminder.channelName,
    );
  }

  Future<bool> checkPermission() => _checkPermission(refreshOnGrant: true);

  Future<bool> _checkPermission({required bool refreshOnGrant}) async {
    final granted =
        await permission.isEnabled() && await _notifications.isChannelEnabled();
    if (_notificationsEnabled != granted) {
      _notificationsEnabled = granted;
      if (!_disposed) {
        _changes.add(null);
        if (refreshOnGrant && granted && enabled) _refresh();
      }
    }
    return granted;
  }

  Future<void> dispose() async {
    _disposed = true;
    if (_initialization != null) _notifications.setTapHandler(null);
    _debounce?.cancel();
    _lifecycle?.dispose();
    final subscription = _locale;
    MoodiaryKVs.reminders.getNotifier().removeListener(_remindersChanged);
    MoodiaryKVs.reminderEnabled.getNotifier().removeListener(_changed);
    await subscription?.cancel();
    await _changes.close();
    await _taps.close();
  }
}
