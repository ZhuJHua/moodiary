import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/desktop.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import '../data/export_scope.dart';
import 'desktop_export_footer.dart';

part 'desktop_scope_picker_page.dart';

class ScopePickerPage extends ConsumerStatefulWidget {
  final ExportScope initial;

  const ScopePickerPage({super.key, required this.initial});

  @override
  ConsumerState<ScopePickerPage> createState() => _ScopePickerPageState();
}

class _ScopePickerPageState extends ConsumerState<ScopePickerPage> {
  late ExportScopeKind _kind = widget.initial.kind;

  final Set<String?> _categoryIds = {};
  MDateRange? _range;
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
        _range = (start: from, end: to);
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
        .where(
          (category) => widget is DesktopScopePickerPage
              ? category.id.isNotEmpty
              : ids.contains(category.id),
        )
        .toList();
    categories.sort((a, b) => a.categoryName.compareTo(b.categoryName));

    if (!mounted) return;
    setState(() {
      _diaries = visible;
      _categories = categories;
      final active = categories.map((c) => c.id).toSet();
      final selectable = {
        ...active,
        if (visible.any((diary) => !active.contains(diary.categoryId))) null,
      };
      _categoryIds.retainAll(selectable);
      _pickedIds.retainAll(visible.map((diary) => diary.id));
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
    final built = _build(l10n);

    return MScaffold(
      appBar: MAppBar(title: Text(l10n.export.selectDiaries)),
      body: _loading
          ? const MSpinner.page()
          : ListView(
              padding: const .symmetric(horizontal: 8, vertical: 8),
              children: [
                RadioGroup<ExportScopeKind>(
                  groupValue: _kind,
                  onChanged: (v) => setState(() => _kind = v!),
                  child: MListGroup(
                    color: context.theme.colors.fillSubtle,
                    children: [
                      for (final kind in ExportScopeKind.values)
                        MListTile.radio(
                          value: kind,
                          title: _kindLabel(l10n, kind),
                          subtitleWidget: _kindHint(l10n, kind),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                if (_kind == .category) _categoryList(l10n),
                if (_kind == .dateRange)
                  Builder(builder: (anchor) => _rangeTile(anchor, l10n)),
                if (_kind == .picked) _diaryList(l10n),
              ],
            ),
      bottomBar: SafeArea(
        minimum: const .fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 50,
          child: MButton(
            label: built == null
                ? l10n.export.nothingSelected
                : l10n.export.confirm,
            onPressed: built == null || _loading
                ? null
                : () => Navigator.of(context).pop(built),
          ),
        ),
      ),
    );
  }

  String _kindLabel(Translations l10n, ExportScopeKind kind) => switch (kind) {
    .all => l10n.export.scopeAll,
    .category => l10n.export.scopeByCategory,
    .dateRange => l10n.export.scopeByDate,
    .picked => l10n.export.scopePicked,
  };

  Widget? _kindHint(Translations l10n, ExportScopeKind kind) => kind == .all
      ? Text(l10n.export.entryCount(count: _diaries.length))
      : null;

  Widget _categoryList(Translations l10n) {
    final active = _categories.map((c) => c.id).toSet();
    final uncategorized = _diaries
        .where((d) => !active.contains(d.categoryId))
        .length;

    return MListGroup(
      color: context.theme.colors.fillSubtle,
      children: [
        if (uncategorized > 0)
          MListTile.checkbox(
            value: _categoryIds.contains(null),
            title: l10n.export.uncategorized,
            subtitle: l10n.export.entryCount(count: uncategorized),
            onChanged: (v) => setState(() {
              v ? _categoryIds.add(null) : _categoryIds.remove(null);
            }),
          ),
        for (final category in _categories)
          MListTile.checkbox(
            value: _categoryIds.contains(category.id),
            title: category.categoryName,
            subtitle: l10n.export.entryCount(
              count: _diaries.where((d) => d.categoryId == category.id).length,
            ),
            onChanged: (v) => setState(() {
              v
                  ? _categoryIds.add(category.id)
                  : _categoryIds.remove(category.id);
            }),
          ),
      ],
    );
  }

  Widget _rangeTile(BuildContext anchor, Translations l10n) {
    final range = _range;
    return MListGroup(
      color: context.theme.colors.fillSubtle,
      children: [
        MListTile(
          title: l10n.export.dateRange,
          subtitle: range == null
              ? l10n.export.tapToPick
              : l10n.export.dateRangeValue(
                  from: _date(range.start),
                  to: _date(range.end),
                ),
          leading: const Icon(LucideIcons.calendarRange),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => _pickRange(anchor),
        ),
      ],
    );
  }

  static String _date(DateTime t) =>
      '${t.year}/${t.month.toString().padLeft(2, '0')}/${t.day.toString().padLeft(2, '0')}';

  Future<void> _pickRange(BuildContext anchor) async {
    final now = DateTime.now();
    final earliest = _diaries.isEmpty
        ? DateTime(now.year - 1)
        : _diaries.last.time.toLocal();
    final picked = await MDateRangePicker.show(
      context,
      anchor: .widget(anchor),
      first: DateTime(earliest.year, earliest.month, earliest.day),
      last: now,
      initial: _range,
    );
    if (mounted && picked != null) setState(() => _range = picked.range);
  }

  Widget _diaryTile(Diary diary) {
    final snippet = diarySnippet(diary.contentText, maxChars: 48);
    final date = _date(diary.time.toLocal());
    return MListTile.checkbox(
      value: _pickedIds.contains(diary.id),
      titleWidget: Text(
        snippet.isEmpty ? date : snippet,
        maxLines: 1,
        overflow: .ellipsis,
        style: context.theme.typography.bodyLarge.text,
      ),
      subtitle: snippet.isEmpty ? null : date,
      onChanged: (picked) => setState(() {
        picked ? _pickedIds.add(diary.id) : _pickedIds.remove(diary.id);
      }),
    );
  }

  Widget _diaryList(Translations l10n) {
    return MListGroup(
      color: context.theme.colors.fillSubtle,
      children: [
        MListTile.checkbox(
          value: _pickedIds.length == _diaries.length && _diaries.isNotEmpty,
          title: l10n.export.selectAll,
          onChanged: _diaries.isEmpty
              ? null
              : (selected) => setState(() {
                  _pickedIds.clear();
                  if (selected) _pickedIds.addAll(_diaries.map((d) => d.id));
                }),
        ),
        for (final diary in _diaries) _diaryTile(diary),
      ],
    );
  }
}
