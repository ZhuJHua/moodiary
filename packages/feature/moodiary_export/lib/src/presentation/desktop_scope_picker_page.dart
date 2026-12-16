part of 'scope_picker_page.dart';

class DesktopScopePickerPage extends ScopePickerPage {
  const DesktopScopePickerPage({
    super.key,
    required super.initial,
    required this.parent,
  });
  final String parent;
  @override
  ConsumerState<ScopePickerPage> createState() =>
      _DesktopScopePickerPageState();
}

class _DesktopScopePickerPageState extends _ScopePickerPageState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final built = _build(t);
    final type = context.theme.typography;
    final counts = <String?, int>{for (final c in _categories) c.id: 0};
    for (final diary in _diaries) {
      final id = counts.containsKey(diary.categoryId) ? diary.categoryId : null;
      counts[id] = (counts[id] ?? 0) + 1;
    }
    final categories = <String?, String>{
      if (counts.containsKey(null)) null: t.export.uncategorized,
      for (final c in _categories) c.id: c.categoryName,
    };
    final count = switch (built) {
      AllDiariesScope() => _diaries.length,
      CategoryScope() => _categoryIds.fold<int>(
        0,
        (n, id) => n + (counts[id] ?? 0),
      ),
      PickedScope() => _pickedIds.length,
      DateRangeScope() => built.filter(_diaries).length,
      null => 0,
    };
    final summary = [
      if (built != null) built.detail ?? _kindLabel(t, _kind),
      t.export.entryCount(count: count),
    ].join(' · ');
    return DesktopSettingsPage(
      title: t.export.selectDiaries,
      parents: [t.export.pageTitle, (widget as DesktopScopePickerPage).parent],
      footer: DesktopExportFooter(
        summary: Text(
          _loading
              ? t.export.counting
              : built == null
              ? t.export.nothingSelected
              : summary,
          style: type.bodyMedium.textMuted,
          maxLines: 2,
          overflow: .ellipsis,
        ),
        actions: [
          MButton(
            label: t.export.confirm,
            onPressed: _loading || built == null || count == 0
                ? null
                : () => Navigator.of(context).pop(built),
          ),
        ],
      ),
      slivers: [
        if (_loading)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else ...[
          SliverToBoxAdapter(
            child: RadioGroup<ExportScopeKind>(
              groupValue: _kind,
              onChanged: (value) => setState(() => _kind = value!),
              child: Column(
                children: [
                  MListHeader(title: t.export.scopeTitle, first: true),
                  MListGroup(
                    children: [
                      for (final kind in ExportScopeKind.values)
                        MListTile.radio(
                          value: kind,
                          title: _kindLabel(t, kind),
                          subtitleWidget:
                              kind == .category && _categoryIds.isNotEmpty
                              ? Text(
                                  t.common.categoryCount(
                                    count: _categoryIds.length,
                                  ),
                                )
                              : _kindHint(t, kind),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_kind == .category) ...[
            SliverToBoxAdapter(
              child: MListHeader(
                title: t.export.chooseCategories,
                trailing: Text(
                  t.common.categoryCount(count: categories.length),
                  style: type.bodySmall.textMuted,
                ),
              ),
            ),
            SliverList.builder(
              itemCount: (categories.length + 1) ~/ 2,
              itemBuilder: (_, index) => Row(
                children: [
                  for (final id in categories.keys.skip(index * 2).take(2))
                    Expanded(
                      child: MListTile.checkbox(
                        value: _categoryIds.contains(id),
                        title: categories[id]!,
                        subtitle: t.export.entryCount(count: counts[id]!),
                        onChanged: (check) => setState(() {
                          check
                              ? _categoryIds.add(id)
                              : _categoryIds.remove(id);
                        }),
                      ),
                    ),
                  if (index * 2 + 1 == categories.length) const Spacer(),
                ],
              ),
            ),
          ],
          if (_kind == .dateRange)
            SliverToBoxAdapter(
              child: Builder(builder: (anchor) => _rangeTile(anchor, t)),
            ),
          if (_kind == .picked) ...[
            SliverToBoxAdapter(
              child: MListTile.checkbox(
                value:
                    _pickedIds.length == _diaries.length && _diaries.isNotEmpty,
                title: t.export.selectAll,
                onChanged: _diaries.isEmpty
                    ? null
                    : (all) => setState(() {
                        _pickedIds.clear();
                        if (all) _pickedIds.addAll(_diaries.map((d) => d.id));
                      }),
              ),
            ),
            SliverList.builder(
              itemCount: _diaries.length,
              itemBuilder: (_, i) => _diaryTile(_diaries[i]),
            ),
          ],
        ],
      ],
    );
  }
}
