import 'package:intl/intl.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

const _zhWeekdays = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];

bool _isZh(BuildContext context) {
  final widgetLocale = Localizations.maybeLocaleOf(context)?.languageCode;
  final appLocale = LocaleSettings.currentLocale.languageCode;
  return appLocale == 'zh' || widgetLocale == 'zh';
}

/// `2026 年 12 月 13 日 星期日 15:20` (zh) or localized equivalent.
String formatEditorDateTime(BuildContext context, DateTime time) {
  final local = time.toLocal();
  if (_isZh(context)) {
    final weekday = _zhWeekdays[local.weekday - 1];
    return '${local.year} 年 ${local.month} 月 ${local.day} 日 $weekday ${_hm(local)}';
  }
  return DateFormat.yMMMEd('en_US').add_Hm().format(local);
}

/// `12/13 周日 15:20` (zh) or localized equivalent.
String formatDesktopDateTime(BuildContext context, DateTime time) {
  final local = time.toLocal();
  if (_isZh(context)) {
    final weekday = _zhWeekdays[local.weekday - 1];
    return '${formatDesktopRowDate(local)} 周${weekday.substring(2)} ${_hm(local)}';
  }
  return DateFormat.MMMEd('en_US').add_Hm().format(local);
}

/// `12 月 14 日 星期日` (zh) or localized equivalent.
String formatDesktopMonthDayWeekday(BuildContext context, DateTime time) {
  final local = time.toLocal();
  if (_isZh(context)) {
    final weekday = _zhWeekdays[local.weekday - 1];
    return '${local.month} 月 ${local.day} 日 $weekday';
  }
  return DateFormat.MMMMEEEEd('en_US').format(local);
}

/// `2026 年 12 月` (zh) or localized equivalent.
String formatDesktopMonthGroup(BuildContext context, DateTime time) {
  final local = time.toLocal();
  if (_isZh(context)) {
    return '${local.year} 年 ${local.month} 月';
  }
  return DateFormat.yMMMM('en_US').format(local);
}

/// `12/13`
String formatDesktopRowDate(DateTime time) {
  final local = time.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '$month/$day';
}

/// `15:42`
String formatDesktopClock(DateTime time) => _hm(time.toLocal());

String _hm(DateTime local) =>
    '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';

String formatDesktopMonthDay(BuildContext context, DateTime date) {
  final local = date.toLocal();
  if (_isZh(context)) return '${local.month} 月 ${local.day} 日';
  return DateFormat.MMMd('en_US').format(local);
}

String formatDesktopWeekday(BuildContext context, DateTime date) =>
    _isZh(context)
    ? '周${_zhWeekdays[date.weekday - 1].substring(2)}'
    : DateFormat.E('en_US').format(date);

String formatDesktopFullDate(BuildContext context, DateTime date) {
  final local = date.toLocal();
  if (_isZh(context)) {
    return '${local.year} 年 ${formatDesktopMonthDay(context, local)}';
  }
  return DateFormat.yMMMMd('en_US').format(local);
}
