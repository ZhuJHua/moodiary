import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import '../../data/export_scope.dart';
import 'scope_picker_controller.dart';

String scopeKindLabel(Translations l10n, ExportScopeKind kind) =>
    switch (kind) {
      .all => l10n.export.scopeAll,
      .category => l10n.export.scopeByCategory,
      .dateRange => l10n.export.scopeByDate,
      .picked => l10n.export.scopePicked,
    };

Widget? scopeKindHint(
  ScopePickerController controller,
  Translations l10n,
  ExportScopeKind kind,
) => kind == .all
    ? Text(l10n.export.entryCount(count: controller.diaries.length))
    : null;

Widget scopeRangeTile(
  BuildContext context,
  ScopePickerController controller,
  BuildContext anchor,
  Translations l10n,
) {
  final range = controller.range;
  return MListGroup(
    color: context.theme.colors.fillSubtle,
    children: [
      MListTile(
        title: l10n.export.dateRange,
        subtitle: range == null
            ? l10n.export.tapToPick
            : _range(context, range.start, range.end),
        leading: const Icon(LucideIcons.calendarRange),
        trailing: const Icon(LucideIcons.chevronRight),
        onTap: () => _pickRange(context, controller, anchor),
      ),
    ],
  );
}

String scopeLabel(BuildContext context, ExportScope scope) => switch (scope) {
  CategoryScope(:final names) => names,
  DateRangeScope(:final from, :final to) => _range(context, from, to),
  AllDiariesScope() ||
  PickedScope() => scopeKindLabel(context.l10n, scope.kind),
};

String _range(BuildContext context, DateTime from, DateTime to) =>
    context.l10n.export.dateRangeValue(
      from: TimeFormat.longDate(from),
      to: TimeFormat.longDate(to),
    );

Future<void> _pickRange(
  BuildContext context,
  ScopePickerController controller,
  BuildContext anchor,
) async {
  final now = DateTime.now();
  final earliest = controller.diaries.isEmpty
      ? DateTime(now.year - 1)
      : controller.diaries.last.time.toLocal();
  final picked = await MDateRangePicker.show(
    context,
    anchor: .widget(anchor),
    first: DateTime(earliest.year, earliest.month, earliest.day),
    last: now,
    initial: controller.range,
  );
  if (context.mounted && picked != null) controller.setRange(picked.range);
}

Widget scopeDiaryTile(
  BuildContext context,
  ScopePickerController controller,
  Diary diary,
) {
  final snippet = diarySnippet(diary.contentText, maxChars: 48);
  final date = TimeFormat.longDate(diary.time);
  return MListTile.checkbox(
    value: controller.pickedIds.contains(diary.id),
    titleWidget: Text(
      snippet.isEmpty ? date : snippet,
      maxLines: 1,
      overflow: .ellipsis,
    ),
    subtitle: snippet.isEmpty ? null : date,
    onChanged: (picked) => controller.pick(diary.id, picked),
  );
}
