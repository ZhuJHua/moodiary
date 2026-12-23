import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:mui/mui.dart';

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
      subtitle: '${reminderDaysLabel(context, _days)} $time'.trim(),
      showCloseButton: true,
      leadingAction: widget.reminder == null
          ? null
          : MButton(
              variant: .link,
              foregroundColor: context.theme.colors.danger.text,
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
            MFormSection(l10n.reminder.timeLabel),
            MTimeWheel(
              hour: _hour,
              minute: _minute,
              onValidityChanged: (valid) => setState(() => _validTime = valid),
              onChanged: (hour, minute) => setState(() {
                _hour = hour;
                _minute = minute;
              }),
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
                  for (final day in reminderWeekdays(context))
                    Expanded(
                      child: Semantics(
                        label: l10n.reminder.weekdays[day - 1],
                        selected: _days.contains(day),
                        child: MButton(
                          variant: _days.contains(day) ? .filled : .neutral,
                          label: l10n.reminder.weekdayShort[day - 1],
                          onPressed: () => setState(() {
                            if (!_days.remove(day)) _days.add(day);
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
