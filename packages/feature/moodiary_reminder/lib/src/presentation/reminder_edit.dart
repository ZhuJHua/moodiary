import 'package:mui/mui.dart';

import '../application/reminder_service.dart';
import '../data/reminder.dart';
import 'reminder_permission.dart';

class ReminderEditResult {
  const ReminderEditResult({this.reminder, this.deleted = false});
  final Reminder? reminder;
  final bool deleted;
}

Future<void> editReminder(
  BuildContext context,
  ReminderService service, {
  required Future<ReminderEditResult?> Function(int id) present,
  Reminder? reminder,
}) async {
  final items = service.reminders;
  final id =
      reminder?.id ??
      List.generate(
        Reminder.maxCount,
        (index) => index + 1,
      ).firstWhere((id) => !items.any((item) => item.id == id));
  final result = await present(id);
  if (result == null || !context.mounted) return;
  if (result.deleted) {
    await service.remove(id);
  } else if (result.reminder case final updated?) {
    var enable = false;
    if (items.isEmpty) {
      final pointer = context.theme.density.mode == .pointer;
      final allowed = await ensureReminderPermission(context, service);
      enable = allowed || pointer;
    }
    await service.save(updated);
    if (enable) await service.setEnabled(true);
  }
}
