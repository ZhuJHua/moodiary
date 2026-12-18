import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:mui/mui.dart';

import 'settings_page.dart';

class DesktopReminderSettingsPage extends ConsumerStatefulWidget {
  const DesktopReminderSettingsPage({super.key});

  @override
  ConsumerState<DesktopReminderSettingsPage> createState() =>
      _DesktopReminderSettingsPageState();
}

class _DesktopReminderSettingsPageState
    extends ConsumerState<DesktopReminderSettingsPage> {
  late final _service = ref.read(reminderServiceProvider);
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run(_service.checkPermission);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error, stack) {
      logger.e('Reminder action failed', error: error, stackTrace: stack);
      if (mounted) toast.error(message: context.l10n.reminder.failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit([Reminder? reminder]) => editReminder(
    context,
    _service,
    reminder: reminder,
    present: (id) => MSheet.show<ReminderEditResult>(
      context,
      width: 440,
      builder: (_) => DesktopReminderEditSheet(id: id, reminder: reminder),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(reminderStateProvider);
    final theme = context.theme;
    final items = state.reminders;
    final canAdd = items.length < Reminder.maxCount;

    final t = l10n.desktop;
    final summary = items.isEmpty
        ? t.addTimeFirst
        : !state.enabled
        ? l10n.reminder.off
        : t.enabledTimes(count: items.where((item) => item.enabled).length);
    return DesktopSettingsPage(
      title: t.reminders,
      slivers: [
        if (state.enabled && !state.notificationsEnabled)
          SliverPadding(
            padding: const .only(bottom: 12),
            sliver: SliverToBoxAdapter(
              child: MCallout(
                level: .error,
                icon: LucideIcons.bellOff,
                title: l10n.reminder.notificationsOff,
                message: l10n.reminder.notificationsOffHint,
                actionLabel: l10n.reminder.enableNotifications,
                onAction: () => _run(() async {
                  await ensureReminderPermission(context, _service);
                }),
              ),
            ),
          ),
        MSliverSettingGroup(
          first: true,
          title: t.general,
          children: [
            MListTile.switchTile(
              title: l10n.reminder.enable,
              subtitle: summary,
              value: state.enabled,
              onChanged: items.isEmpty
                  ? null
                  : (enabled) => _run(() async {
                      if (!enabled ||
                          await ensureReminderPermission(context, _service)) {
                        await _service.setEnabled(enabled);
                      }
                    }),
            ),
          ],
        ),
        MSliverSettingGroup(
          title: l10n.reminder.times,
          trailing: MButton(
            label: l10n.reminder.add,
            variant: .tonal,
            size: .sm,
            icon: const Icon(LucideIcons.plus, size: 14),
            onPressed: canAdd && !_busy ? () => _run(_edit) : null,
          ),
          children: [
            ...items.map((reminder) {
              final days = reminderDaysLabel(l10n, reminder.weekdays);
              final color = state.enabled && reminder.enabled
                  ? theme.colors.text
                  : theme.colors.textMuted;
              return MListTile(
                titleWidget: Text(
                  reminder.time,
                  style: theme.typography.bodyMedium.withColor(color).tabular,
                ),
                subtitle: days,
                trailing: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: theme.colors.textMuted,
                ),
                hoverActions: [
                  MSwitch(
                    semanticLabel: '${reminder.time}, $days',
                    value: reminder.enabled,
                    onChanged: (enabled) => _run(
                      () => _service.save(reminder.withEnabled(enabled)),
                    ),
                  ),
                ],
                contextMenu: [
                  MMenuEntry(
                    value: reminder.id,
                    label: l10n.reminder.enable,
                    selected: reminder.enabled,
                    onSelected: () => _run(
                      () => _service.save(
                        reminder.withEnabled(!reminder.enabled),
                      ),
                    ),
                  ),
                ],
                onTap: _busy ? null : () => _run(() => _edit(reminder)),
              );
            }),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                child: Text(
                  t.noTimes,
                  style: theme.typography.bodyMedium.textMuted,
                ),
              ),
          ],
        ),
        MSliverSettingGroup(
          title: l10n.reminder.notifications,
          children: [
            MListTile.select<ReminderTapAction>(
              title: l10n.reminder.tapAction,
              value: state.tapAction,
              options: [
                MSelectOption(
                  value: ReminderTapAction.openApp,
                  label: l10n.reminder.openApp,
                ),
                MSelectOption(
                  value: ReminderTapAction.newDiary,
                  label: l10n.reminder.newDiary,
                ),
              ],
              onChanged: _busy
                  ? null
                  : (picked) => _run(() async => _service.setTapAction(picked)),
            ),
            if (state.notificationsEnabled)
              MListTile(
                title: l10n.reminder.test,
                trailing: MButton(
                  label: t.testNow,
                  variant: .neutral,
                  onPressed: _busy ? null : _test,
                ),
                onTap: _test,
              ),
            MListTile(
              title: l10n.reminder.notificationSettings,
              trailing: const Icon(LucideIcons.externalLink, size: 20),
              onTap: () => _run(_service.permission.openSettings),
            ),
          ],
        ),
      ],
    );
  }

  void _test() => _run(() async {
    if (!await ensureReminderPermission(context, _service)) {
      return;
    }
    await _service.sendTest();
    if (mounted) {
      toast.success(message: context.l10n.reminder.testSent);
    }
  });
}

class DesktopReminderEditSheet extends ConsumerStatefulWidget {
  const DesktopReminderEditSheet({super.key, required this.id, this.reminder});
  final int id;
  final Reminder? reminder;

  @override
  ConsumerState<DesktopReminderEditSheet> createState() =>
      _DesktopReminderEditSheetState();
}

class _DesktopReminderEditSheetState
    extends ConsumerState<DesktopReminderEditSheet> {
  late final _now = DateTime.now();
  late int _hour = widget.reminder?.hour ?? _now.hour;
  late int _minute = widget.reminder?.minute ?? _now.minute;
  bool _validTime = true;
  late Set<int> _days = {
    ...(widget.reminder?.weekdays ?? ReminderPreset.everyDay.days),
  };
  late ReminderPreset _repeat = ReminderPreset.of(_days);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = context.theme;
    final enabled =
        widget.reminder == null ||
        ref.watch(
          reminderStateProvider.select(
            (state) =>
                state.reminders
                    .where((reminder) => reminder.id == widget.id)
                    .firstOrNull
                    ?.enabled ??
                widget.reminder!.enabled,
          ),
        );
    final time =
        '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';
    return MSheetScaffold<ReminderEditResult>(
      icon: LucideIcons.alarmClock,
      title: widget.reminder == null
          ? l10n.reminder.create
          : l10n.reminder.edit,
      subtitle: '${reminderDaysLabel(l10n, _days)} $time'.trim(),
      showCloseButton: true,
      leadingAction: widget.reminder == null
          ? null
          : MButton(
              variant: .danger,
              icon: const Icon(LucideIcons.trash2, size: 16),
              label: l10n.reminder.delete,
              onPressed: () async {
                final confirmed = await MAlert.confirm(
                  context,
                  title: l10n.reminder.delete,
                  message: l10n.reminder.deleteMessage,
                  confirmLabel: l10n.reminder.delete,
                  cancelLabel: l10n.common.cancel,
                  isDestructive: true,
                );
                if (confirmed && context.mounted) {
                  Navigator.of(context)
                      .pop(const ReminderEditResult(deleted: true));
                }
              },
            ),
      actions: [
        MAction(label: l10n.common.cancel, role: .cancel),
        MAction(
          label: l10n.common.save,
          role: .confirm,
          isPrimary: true,
          enabled: _days.isNotEmpty && _validTime,
          onPressed: () => Navigator.of(context).pop(
            ReminderEditResult(
              reminder: Reminder(
                id: widget.id,
                hour: _hour,
                minute: _minute,
                weekdays: _days,
                enabled: enabled,
              ),
            ),
          ),
        ),
      ],
      child: Padding(
        padding: const .only(bottom: 4),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 8,
          children: [
            MFormSection(l10n.desktop.reminderTime),
            MTimeWheel(
              hour: _hour,
              minute: _minute,
              onValidityChanged: (valid) => setState(() => _validTime = valid),
              onChanged: (hour, minute) => setState(() {
                _hour = hour;
                _minute = minute;
              }),
            ),
            Text(
              l10n.desktop.timeKeys,
              style: theme.typography.labelSmall.textMuted,
            ),
            Column(
              crossAxisAlignment: .stretch,
              spacing: 4,
              children: [
                MFormSection(l10n.reminder.repeat),
                MSegmentedControl<ReminderPreset>(
                  height: 32,
                  selected: _repeat,
                  options: [
                    MSegmentOption(
                      value: ReminderPreset.everyDay,
                      label: l10n.reminder.everyDay,
                    ),
                    MSegmentOption(
                      value: ReminderPreset.workdays,
                      label: l10n.reminder.workdays,
                    ),
                    MSegmentOption(
                      value: ReminderPreset.weekend,
                      label: l10n.reminder.weekend,
                    ),
                    MSegmentOption(
                      value: ReminderPreset.custom,
                      label: l10n.common.custom,
                    ),
                  ],
                  onChanged: (mode) => setState(() {
                    _repeat = mode;
                    if (mode != ReminderPreset.custom) _days = mode.days;
                  }),
                ),
              ],
            ),
            if (_repeat == ReminderPreset.custom)
              Row(
                spacing: 6,
                children: [
                  for (var index = 0; index < 7; index++)
                    Expanded(
                      child: Semantics(
                        label: l10n.reminder.weekdays[index],
                        selected: _days.contains(index + 1),
                        child: MButton(
                          variant: _days.contains(index + 1)
                              ? .filled
                              : .neutral,
                          label: l10n.reminder.weekdayShort[index],
                          onPressed: () => setState(() {
                            if (!_days.remove(index + 1)) _days.add(index + 1);
                          }),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
