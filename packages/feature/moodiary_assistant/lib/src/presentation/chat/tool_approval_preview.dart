import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/tool_approval.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_tools/moodiary_tools.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

const int _kPreviewRows = 3;

typedef ToolApprovalLine = ({String label, String value});

class ToolApprovalPreview {
  final String subtitle;
  final List<ToolApprovalLine> lines;
  final String? warning;
  final String confirmLabel;

  const ToolApprovalPreview({
    required this.subtitle,
    required this.lines,
    required this.confirmLabel,
    this.warning,
  });
}

Future<ToolApprovalPreview> buildToolApprovalPreview(
  WidgetRef ref,
  ToolApprovalRequest request,
  Translations l10n, {
  DateTime Function()? now,
}) {
  final items = assistantToolItems(request.args);
  final ids = assistantToolIds(request.args);
  return switch (request.tool) {
    .createDiary => _createDiary(l10n, items, now: (now ?? DateTime.now)()),
    .updateDiary => _updateDiary(ref, l10n, items),
    .deleteDiary => _diaries(
      ref,
      l10n,
      ids,
      confirmLabel: l10n.assistant.approvalConfirmTrash,
    ),
    .createCategory => Future.value(
      ToolApprovalPreview(
        subtitle: l10n.assistant.approvalItemCount(count: items.length),
        lines: [
          for (final item in items.take(_kPreviewRows))
            (
              label: l10n.assistant.approvalFieldName,
              value: _str(item['name']),
            ),
        ],
        confirmLabel: l10n.assistant.approvalConfirmCreate,
      ),
    ),
    .updateCategory => _updateCategory(ref, l10n, items),
    .deleteCategory => _categories(ref, l10n, ids),
    .rememberFact => Future.value(
      ToolApprovalPreview(
        subtitle: l10n.assistant.approvalItemCount(count: items.length),
        lines: [
          for (final item in items.take(_kPreviewRows))
            (label: '', value: _str(item['text'])),
        ],
        confirmLabel: l10n.assistant.approvalConfirmRemember,
      ),
    ),
    .forgetFact => _facts(ref, l10n, ids),
    _ => Future.value(
      ToolApprovalPreview(
        subtitle: '',
        lines: const [],
        confirmLabel: l10n.common.ok,
      ),
    ),
  };
}

String _str(Object? v) => v?.toString().trim() ?? '';

int _chars(String text) => text.replaceAll(RegExp(r'\s+'), '').length;

String _diaryLabel(Diary diary) {
  final date = TimeFormat.monthDay(diary.time);
  final snippet = diarySnippet(diary.contentText, maxChars: 40);
  return snippet.isEmpty ? date : '$date · $snippet';
}

List<ToolApprovalLine> _bodyAdditions(
  Translations l10n,
  Map<String, dynamic> item,
) => [
  if (item['prepend'] != null)
    (label: l10n.assistant.approvalFieldPrepend, value: _str(item['prepend'])),
  if (item['append'] != null)
    (label: l10n.assistant.approvalFieldAppend, value: _str(item['append'])),
];

String _formatResolvedTime(
  Object? raw, {
  required DateTime reference,
  required String subject,
}) {
  if (raw != null && raw is! String) return _str(raw);
  try {
    return TimeFormat.listDateTime(
      resolveDiaryTime(raw, reference: reference, subject: subject),
    );
  } on ToolArgumentException {
    return _str(raw);
  }
}

Future<ToolApprovalPreview> _createDiary(
  Translations l10n,
  List<Map<String, dynamic>> items, {
  required DateTime now,
}) async {
  return ToolApprovalPreview(
    subtitle: l10n.assistant.approvalDiaryCount(count: items.length),
    lines: [
      for (final item in items.take(_kPreviewRows)) ...[
        (
          label: '',
          value:
              '${diarySnippet(_str(item['content']), maxChars: 40)}'
              ' · ${l10n.assistant.approvalContentNew(count: _chars(_str(item['content'])))}',
        ),
        (
          label: l10n.assistant.approvalFieldTime,
          value: _formatResolvedTime(
            item['time'],
            reference: now,
            subject: 'create_diary',
          ),
        ),
      ],
    ],
    confirmLabel: l10n.assistant.approvalConfirmCreate,
  );
}

List<ToolApprovalLine> _timeChange(
  Translations l10n,
  Map<String, dynamic> item,
  Diary? diary,
) {
  if (item['time'] == null) return const [];
  return [
    (
      label: l10n.assistant.approvalFieldTime,
      value: diary == null
          ? _str(item['time'])
          : '${TimeFormat.listDateTime(diary.time)} → '
                '${_formatResolvedTime(item['time'], reference: diary.time, subject: 'update_diary')}',
    ),
  ];
}

Future<ToolApprovalPreview> _updateDiary(
  WidgetRef ref,
  Translations l10n,
  List<Map<String, dynamic>> items,
) async {
  final diaries = ref.read(diaryRepositoryProvider);
  final categories = ref.read(categoryRepositoryProvider);
  final rewrites = items.any((item) => item.containsKey('content'));
  if (items.isEmpty) {
    return ToolApprovalPreview(
      subtitle: '',
      lines: const [],
      confirmLabel: l10n.assistant.approvalConfirmUpdate,
    );
  }

  Future<String> categoryName(
    Object? id, {
    required bool treatDeletedAsNone,
  }) async {
    final key = _str(id);
    if (key.isEmpty) return l10n.assistant.approvalNoCategory;
    final category = await categories.getCategoryById(key);
    if (category == null) return key;
    if (category.deleted) {
      return treatDeletedAsNone ? l10n.assistant.approvalNoCategory : key;
    }
    return category.categoryName;
  }

  if (items.length == 1) {
    final item = items.single;
    final diary = await diaries.getDiaryByBusinessId(_str(item['id']));
    final lines = <ToolApprovalLine>[];
    if (item.containsKey('categoryId')) {
      lines.add((
        label: l10n.assistant.approvalFieldCategory,
        value:
            '${await categoryName(diary?.categoryId, treatDeletedAsNone: true)} → '
            '${await categoryName(item['categoryId'], treatDeletedAsNone: false)}',
      ));
    }
    if (item['content'] != null) {
      lines.add((
        label: l10n.assistant.approvalFieldContent,
        value: l10n.assistant.approvalContentRewrite(
          from: _chars(MediaMarkup.body(diary?.contentText ?? '')),
          to: _chars(_str(item['content'])),
        ),
      ));
    }
    lines.addAll(_bodyAdditions(l10n, item));
    lines.addAll(_timeChange(l10n, item, diary));
    for (final field in ['mood', 'tags']) {
      if (!item.containsKey(field)) continue;
      final label = switch (field) {
        'mood' => l10n.assistant.approvalFieldMood,
        _ => l10n.assistant.approvalFieldTags,
      };
      final value = item[field];
      final mood = field == 'mood' ? toolMood(value) : null;
      lines.add((
        label: label,
        value: mood != null
            ? mood.labelOf(l10n)
            : value == null
            ? l10n.assistant.approvalCleared
            : value is List
            ? value.join(', ')
            : _str(value),
      ));
    }
    return ToolApprovalPreview(
      subtitle: diary == null ? _str(item['id']) : _diaryLabel(diary),
      lines: lines,
      warning: rewrites ? l10n.assistant.approvalOverwriteWarning : null,
      confirmLabel: rewrites
          ? l10n.assistant.approvalOverwrite
          : l10n.assistant.approvalConfirmUpdate,
    );
  }

  final sameCategory = items.every(
    (i) =>
        i.containsKey('categoryId') &&
        i['categoryId'] == items.first['categoryId'],
  );
  final subtitle = [
    l10n.assistant.approvalDiaryCount(count: items.length),
    if (sameCategory)
      l10n.assistant.approvalCategoryTo(
        name: await categoryName(
          items.first['categoryId'],
          treatDeletedAsNone: false,
        ),
      ),
  ].join(' · ');
  final lines = <ToolApprovalLine>[];
  for (final item in items.take(_kPreviewRows)) {
    final diary = await diaries.getDiaryByBusinessId(_str(item['id']));
    lines.add((
      label: '',
      value: diary == null ? _str(item['id']) : _diaryLabel(diary),
    ));
    lines.addAll(_bodyAdditions(l10n, item));
    lines.addAll(_timeChange(l10n, item, diary));
  }
  if (items.length > _kPreviewRows) {
    lines.add((
      label: '',
      value: l10n.assistant.approvalMore(count: items.length - _kPreviewRows),
    ));
  }
  return ToolApprovalPreview(
    subtitle: subtitle,
    lines: lines,
    warning: rewrites ? l10n.assistant.approvalOverwriteWarning : null,
    confirmLabel: rewrites
        ? l10n.assistant.approvalOverwrite
        : l10n.assistant.approvalConfirmUpdateCount(count: items.length),
  );
}

Future<ToolApprovalPreview> _diaries(
  WidgetRef ref,
  Translations l10n,
  List<String> ids, {
  required String confirmLabel,
}) async {
  final repo = ref.read(diaryRepositoryProvider);
  final lines = <ToolApprovalLine>[];
  for (final id in ids.take(_kPreviewRows)) {
    final diary = await repo.getDiaryByBusinessId(id);
    lines.add((label: '', value: diary == null ? id : _diaryLabel(diary)));
  }
  if (ids.length > _kPreviewRows) {
    lines.add((
      label: '',
      value: l10n.assistant.approvalMore(count: ids.length - _kPreviewRows),
    ));
  }
  return ToolApprovalPreview(
    subtitle: l10n.assistant.approvalDiaryCount(count: ids.length),
    lines: lines,
    confirmLabel: confirmLabel,
  );
}

Future<ToolApprovalPreview> _updateCategory(
  WidgetRef ref,
  Translations l10n,
  List<Map<String, dynamic>> items,
) async {
  final repo = ref.read(categoryRepositoryProvider);
  final lines = <ToolApprovalLine>[];
  for (final item in items.take(_kPreviewRows)) {
    final current = await repo.getCategoryById(_str(item['id']));
    final currentName = (current != null && !current.deleted)
        ? current.categoryName
        : _str(item['id']);
    if (item['name'] != null) {
      lines.add((
        label: l10n.assistant.approvalFieldName,
        value: '$currentName → ${_str(item['name'])}',
      ));
    }
    if (item.containsKey('color')) {
      lines.add((
        label: l10n.assistant.approvalFieldColor,
        value:
            '$currentName: ${item['color'] == null ? l10n.assistant.approvalCleared : _str(item['color'])}',
      ));
    }
  }
  return ToolApprovalPreview(
    subtitle: l10n.assistant.approvalItemCount(count: items.length),
    lines: lines,
    confirmLabel: items.length == 1
        ? l10n.assistant.approvalConfirmUpdate
        : l10n.assistant.approvalConfirmUpdateCount(count: items.length),
  );
}

Future<ToolApprovalPreview> _categories(
  WidgetRef ref,
  Translations l10n,
  List<String> ids,
) async {
  final repo = ref.read(categoryRepositoryProvider);
  final lines = <ToolApprovalLine>[];
  for (final id in ids.take(_kPreviewRows)) {
    final category = await repo.getCategoryById(id);
    final name = (category != null && !category.deleted)
        ? category.categoryName
        : id;
    lines.add((label: '', value: name));
  }
  return ToolApprovalPreview(
    subtitle: l10n.assistant.approvalItemCount(count: ids.length),
    lines: lines,
    warning: l10n.assistant.approvalIrreversible,
    confirmLabel: l10n.assistant.approvalConfirmDelete,
  );
}

Future<ToolApprovalPreview> _facts(
  WidgetRef ref,
  Translations l10n,
  List<String> ids,
) async {
  final repo = ref.read(memoryRepositoryProvider);
  final lines = <ToolApprovalLine>[];
  for (final id in ids.take(_kPreviewRows)) {
    final fact = await repo.get(id);
    lines.add((label: '', value: fact == null ? id : '「${fact.text}」'));
  }
  return ToolApprovalPreview(
    subtitle: l10n.assistant.approvalItemCount(count: ids.length),
    lines: lines,
    warning: l10n.assistant.approvalIrreversible,
    confirmLabel: l10n.assistant.approvalConfirmDelete,
  );
}
