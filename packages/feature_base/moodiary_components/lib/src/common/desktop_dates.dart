import 'package:intl/intl.dart';
import 'package:mui/mui.dart';

String _locale(BuildContext context) =>
    Localizations.localeOf(context).toLanguageTag();

String formatEditorDateTime(BuildContext context, DateTime time) =>
    DateFormat.yMMMEd(_locale(context)).add_Hm().format(time.toLocal());

String formatDesktopDateTime(BuildContext context, DateTime time) =>
    DateFormat.MMMEd(_locale(context)).add_Hm().format(time.toLocal());

String formatDesktopMonthDayWeekday(BuildContext context, DateTime time) =>
    DateFormat.MMMEd(_locale(context)).format(time.toLocal());

String formatDesktopMonthGroup(BuildContext context, DateTime time) =>
    DateFormat.yMMMM(_locale(context)).format(time.toLocal());

String formatDesktopMonthDay(BuildContext context, DateTime time) =>
    DateFormat.MMMd(_locale(context)).format(time.toLocal());

String formatDesktopWeekday(BuildContext context, DateTime time) =>
    DateFormat.E(_locale(context)).format(time.toLocal());

String formatDesktopFullDate(BuildContext context, DateTime time) =>
    DateFormat.yMMMMd(_locale(context)).format(time.toLocal());

String formatDesktopFullDateWeekday(BuildContext context, DateTime time) =>
    DateFormat.yMMMEd(_locale(context)).format(time.toLocal());

String formatDesktopRowDate(BuildContext context, DateTime time) =>
    DateFormat.Md(_locale(context)).format(time.toLocal());

String formatDesktopClock(DateTime time) =>
    DateFormat.Hm().format(time.toLocal());

String formatDesktopEntryTime(BuildContext context, DateTime time) {
  final local = time.toLocal();
  final date = local.year == DateTime.now().year
      ? formatDesktopMonthDay(context, local)
      : formatDesktopYearMonthDay(context, local);
  return '$date ${formatDesktopClock(local)}';
}

String formatDesktopYearMonthDay(BuildContext context, DateTime time) =>
    DateFormat.yMMMd(_locale(context)).format(time.toLocal());

String formatDesktopMonth(BuildContext context, DateTime time) =>
    DateFormat.MMM(_locale(context)).format(time.toLocal());
