import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

String sessionTitle(ChatSession? session, Translations l10n) {
  final title = session?.title.trim() ?? '';
  return title.isEmpty ? l10n.assistant.newChat : title;
}

enum SessionHistoryBucket { today, last7, earlier }

typedef SessionHistoryGroup = ({
  SessionHistoryBucket bucket,
  List<ChatSession> sessions,
});

List<SessionHistoryGroup> sessionHistoryGroups(
  List<ChatSession> sessions, {
  required DateTime now,
}) {
  final local = now.toLocal();
  final today = DateTime(local.year, local.month, local.day);
  final weekAgo = today.subtract(const Duration(days: 7));
  final buckets = <SessionHistoryBucket, List<ChatSession>>{};
  for (final session in sessions) {
    final at = session.updatedAt.toLocal();
    final bucket = !at.isBefore(today)
        ? SessionHistoryBucket.today
        : !at.isBefore(weekAgo)
        ? SessionHistoryBucket.last7
        : SessionHistoryBucket.earlier;
    (buckets[bucket] ??= <ChatSession>[]).add(session);
  }
  return [
    for (final bucket in SessionHistoryBucket.values)
      if (buckets[bucket] case final list?) (bucket: bucket, sessions: list),
  ];
}

class HistoryGroupLabel extends StatelessWidget {
  final SessionHistoryBucket bucket;

  const HistoryGroupLabel(this.bucket, {super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = switch (bucket) {
      .today => l10n.assistant.historyToday,
      .last7 => l10n.assistant.historyLast7,
      .earlier => l10n.assistant.historyEarlier,
    };
    return Padding(
      padding: const .fromLTRB(16, 18, 16, 4),
      child: Text(label, style: context.theme.typography.labelSmall.textMuted),
    );
  }
}
