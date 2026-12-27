import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:mui/mui.dart';

class DesktopReminderSettingsPage extends ConsumerStatefulWidget {
  const DesktopReminderSettingsPage({super.key});

  @override
  ConsumerState<DesktopReminderSettingsPage> createState() =>
      _DesktopReminderSettingsPageState();
}

class _DesktopReminderSettingsPageState
    extends ConsumerState<DesktopReminderSettingsPage>
    with WidgetsBindingObserver {
  late final _service = ref.read(reminderServiceProvider);
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _run(_service.checkPermission);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_run(_service.checkPermission));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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

    final summary = items.isEmpty || !state.enabled
        ? l10n.reminder.off
        : l10n.reminder.enabledTimes(
            count: items.where((item) => item.enabled).length,
          );
    return DesktopSettingsPage(
      title: l10n.reminder.sectionTitle,
      slivers: [
        if (state.enabled && !state.notificationsEnabled)
          SliverPadding(
            padding: const .only(bottom: 12),
            sliver: SliverToBoxAdapter(
              child: MCallout(
                level: .warning,
                icon: LucideIcons.bellOff,
                title: l10n.reminder.notificationsOff,
                message: l10n.reminder.notificationsOffHint,
                actionLabel: l10n.reminder.openSettings,
                onAction: () => _run(() async {
                  if (!await ensureReminderPermission(context, _service)) {
                    await _service.permission.openSettings();
                  }
                }),
              ),
            ),
          ),
        MSliverSettingGroup(
          first: true,
          title: l10n.app.sectionGeneral,
          children: [
            MListTile.switchTile(
              title: l10n.reminder.enable,
              subtitle: summary,
              value: state.enabled,
              onChanged: _busy
                  ? null
                  : (enabled) => _run(() async {
                      if (!enabled) {
                        await _service.setEnabled(false);
                        return;
                      }
                      if (_service.reminders.isEmpty) {
                        await _service.save(
                          Reminder(
                            id: 1,
                            hour: 21,
                            minute: 0,
                            weekdays: ReminderPreset.everyDay.days,
                          ),
                        );
                      }
                      if (context.mounted) {
                        await ensureReminderPermission(context, _service);
                      }
                      await _service.setEnabled(true);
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
              final days = reminderDaysLabel(context, reminder.weekdays);
              final color = state.enabled && reminder.enabled
                  ? theme.colors.text
                  : theme.colors.textMuted;
              return MListTile(
                titleWidget: Text(
                  reminder.time,
                  style: theme.typography.bodyMedium.withColor(color).tabular,
                ),
                subtitle: days,
                trailing: MSwitch(
                  semanticLabel: '${reminder.time}, $days',
                  value: reminder.enabled,
                  onChanged: _busy
                      ? null
                      : (enabled) => _run(
                          () => _service.save(reminder.withEnabled(enabled)),
                        ),
                ),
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
                  l10n.reminder.noTimes,
                  style: theme.typography.bodyMedium.textMuted,
                ),
              ),
          ],
        ),
        if (theme.platform == TargetPlatform.windows)
          SliverPadding(
            padding: const .only(top: 12),
            sliver: SliverToBoxAdapter(
              child: MCallout(message: l10n.reminder.windowsRunningHint),
            ),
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
                  label: l10n.reminder.testNow,
                  variant: .neutral,
                  onPressed: _busy ? null : _test,
                ),
              ),
          ],
        ),
      ],
    );
  }

  void _test() => _run(() async {
    if (!await ensureReminderPermission(context, _service)) {
      await _service.permission.openSettings();
      return;
    }
    await _service.sendTest();
    if (mounted) {
      toast.success(message: context.l10n.reminder.testSent);
    }
  });
}
