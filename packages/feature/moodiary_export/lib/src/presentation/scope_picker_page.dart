import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

import '../data/export_scope.dart';

enum _ScopeKind { all, category, dateRange, picked }

class ScopePickerPage extends ConsumerStatefulWidget {
  final ExportScope initial;

  const ScopePickerPage({super.key, required this.initial});

  @override
  ConsumerState<ScopePickerPage> createState() => _ScopePickerPageState();
}

class _ScopePickerPageState extends ConsumerState<ScopePickerPage> {
  late _ScopeKind _kind = switch (widget.initial) {
    AllDiariesScope() => _ScopeKind.all,
    CategoryScope() => _ScopeKind.category,
    DateRangeScope() => _ScopeKind.dateRange,
    PickedScope() => _ScopeKind.picked,
  };

  final Set<String?> _categoryIds = {};
  DateTimeRange? _range;
  final Set<String> _pickedIds = {};

  List<Category> _categories = const [];
  List<Diary> _diaries = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restore();
    _load();
  }

  void _restore() {
    switch (widget.initial) {
      case CategoryScope(:final categoryIds):
        _categoryIds.addAll(categoryIds);
      case DateRangeScope(:final from, :final to):
        _range = DateTimeRange(start: from, end: to);
      case PickedScope(:final diaryIds):
        _pickedIds.addAll(diaryIds);
      case AllDiariesScope():
        break;
    }
  }

  Future<void> _load() async {
    final repository = ref.read(categoryRepositoryProvider);
    final all = await ref.read(diaryRepositoryProvider).getAllDiaries();
    final visible = all.where((d) => d.show).toList()
      ..sort((a, b) => b.time.compareTo(a.time));

    final ids = visible
        .map((d) => d.categoryId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
    final categories = (await repository.getAllCategories())
        .where((category) => ids.contains(category.id))
        .toList();
    categories.sort((a, b) => a.categoryName.compareTo(b.categoryName));

    if (!mounted) return;
    setState(() {
      _diaries = visible;
      _categories = categories;
      final selectable = {null, ...categories.map((c) => c.id)};
      _categoryIds.retainAll(selectable);
      _loading = false;
    });
  }

  ExportScope? _build(Translations l10n) => switch (_kind) {
    .all => const AllDiariesScope(),
    .category =>
      _categoryIds.isEmpty
          ? null
          : CategoryScope({..._categoryIds}, _categoryLabel(l10n)),
    .dateRange =>
      _range == null ? null : DateRangeScope(_range!.start, _range!.end),
    .picked => _pickedIds.isEmpty ? null : PickedScope({..._pickedIds}),
  };

  String _categoryLabel(Translations l10n) {
    final names = _categoryIds.map((id) {
      if (id == null || id.isEmpty) return l10n.export.uncategorized;
      return _categories
              .where((c) => c.id == id)
              .map((c) => c.categoryName)
              .firstOrNull ??
          l10n.export.deletedCategory;
    }).toList();
    return names.length <= 2
        ? names.join('、')
        : l10n.common.categoryCount(count: names.length);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final built = _build(l10n);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.export.selectDiaries)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const .symmetric(horizontal: 8, vertical: 8),
              children: [
                Card.filled(
                  color: scheme.surfaceContainerLow,
                  margin: .zero,
                  child: RadioGroup<_ScopeKind>(
                    groupValue: _kind,
                    onChanged: (v) => setState(() => _kind = v!),
                    child: Column(
                      children: [
                        for (final kind in _ScopeKind.values)
                          RadioListTile<_ScopeKind>(
                            value: kind,
                            title: Text(_kindLabel(l10n, kind)),
                            subtitle: _kindHint(l10n, kind),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                if (_kind == .category) _categoryList(l10n),
                if (_kind == .dateRange) _rangeTile(l10n),
                if (_kind == .picked) _diaryList(l10n),
              ],
            ),
      bottomNavigationBar: SafeArea(
        minimum: const .fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 50,
          child: FilledButton(
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: .circular(14)),
            ),
            onPressed: built == null || _loading
                ? null
                : () => Navigator.of(context).pop(built),
            child: Text(
              built == null ? l10n.export.nothingSelected : l10n.export.confirm,
            ),
          ),
        ),
      ),
    );
  }

  String _kindLabel(Translations l10n, _ScopeKind kind) => switch (kind) {
    .all => l10n.export.scopeAll,
    .category => l10n.export.scopeByCategory,
    .dateRange => l10n.export.scopeByDate,
    .picked => l10n.export.scopePicked,
  };

  Widget? _kindHint(Translations l10n, _ScopeKind kind) => kind == .all
      ? Text(l10n.export.entryCount(count: _diaries.length))
      : null;

  Widget _categoryList(Translations l10n) {
    final scheme = context.theme.colors;
    final active = _categories.map((c) => c.id).toSet();
    final uncategorized = _diaries
        .where((d) => !active.contains(d.categoryId))
        .length;

    return Card.filled(
      color: scheme.surfaceContainerLow,
      margin: .zero,
      child: Column(
        children: [
          if (uncategorized > 0)
            CheckboxListTile(
              value: _categoryIds.contains(null),
              title: Text(l10n.export.uncategorized),
              subtitle: Text(l10n.export.entryCount(count: uncategorized)),
              onChanged: (v) => setState(() {
                v == true ? _categoryIds.add(null) : _categoryIds.remove(null);
              }),
            ),
          for (final category in _categories)
            CheckboxListTile(
              value: _categoryIds.contains(category.id),
              title: Text(category.categoryName),
              subtitle: Text(
                l10n.export.entryCount(
                  count: _diaries
                      .where((d) => d.categoryId == category.id)
                      .length,
                ),
              ),
              onChanged: (v) => setState(() {
                v == true
                    ? _categoryIds.add(category.id)
                    : _categoryIds.remove(category.id);
              }),
            ),
        ],
      ),
    );
  }

  Widget _rangeTile(Translations l10n) {
    final scheme = context.theme.colors;
    final range = _range;
    return Card.filled(
      color: scheme.surfaceContainerLow,
      margin: .zero,
      child: SettingListTile(
        isFirst: true,
        isLast: true,
        title: l10n.export.dateRange,
        subtitle: range == null
            ? l10n.export.tapToPick
            : l10n.export.dateRangeValue(
                from: _date(range.start),
                to: _date(range.end),
              ),
        leading: const Icon(LucideIcons.calendarRange),
        trailing: const Icon(LucideIcons.chevronRight),
        onTap: _pickRange,
      ),
    );
  }

  static String _date(DateTime t) =>
      '${t.year}/${t.month.toString().padLeft(2, '0')}/${t.day.toString().padLeft(2, '0')}';

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final earliest = _diaries.isEmpty
        ? DateTime(now.year - 1)
        : _diaries.last.time.toLocal();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(earliest.year, earliest.month, earliest.day),
      lastDate: now,
      initialDateRange: _range,
      switchToInputEntryModeIcon: const Icon(LucideIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(LucideIcons.calendarDays),
    );
    if (picked != null) setState(() => _range = picked);
  }

  Widget _diaryTile(Diary diary) {
    final snippet = diarySnippet(diary.contentText, maxChars: 48);
    final date = _date(diary.time.toLocal());
    return CheckboxListTile(
      value: _pickedIds.contains(diary.id),
      title: Text(
        snippet.isEmpty ? date : snippet,
        maxLines: 1,
        overflow: .ellipsis,
      ),
      subtitle: snippet.isEmpty ? null : Text(date),
      onChanged: (picked) => setState(() {
        picked == true ? _pickedIds.add(diary.id) : _pickedIds.remove(diary.id);
      }),
    );
  }

  Widget _diaryList(Translations l10n) {
    final scheme = context.theme.colors;
    return Card.filled(
      color: scheme.surfaceContainerLow,
      margin: .zero,
      child: Column(
        children: [
          CheckboxListTile(
            value: _pickedIds.length == _diaries.length && _diaries.isNotEmpty,
            tristate: true,
            title: Text(l10n.export.selectAll),
            onChanged: (_) => setState(() {
              if (_pickedIds.length == _diaries.length) {
                _pickedIds.clear();
              } else {
                _pickedIds
                  ..clear()
                  ..addAll(_diaries.map((d) => d.id));
              }
            }),
          ),
          const Divider(height: 1),
          for (final diary in _diaries) _diaryTile(diary),
        ],
      ),
    );
  }
}
