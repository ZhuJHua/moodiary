import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import '../toolbar/edge_fade_scroll.dart';
import '../toolbar/toolbar_tools.dart';

class MobileEditorToolbarSettingPage extends ConsumerStatefulWidget {
  const MobileEditorToolbarSettingPage({super.key});

  @override
  ConsumerState<MobileEditorToolbarSettingPage> createState() =>
      _MobileEditorToolbarSettingPageState();
}

enum _Menu { reset }

class _MobileEditorToolbarSettingPageState
    extends ConsumerState<MobileEditorToolbarSettingPage> {
  late final _canTakePhoto = ref.read(filePickerProvider).canTakePhoto;
  bool _supported(ToolbarTool tool) => _canTakePhoto || tool != .camera;
  List<ToolbarTool> _load() => ToolbarPrefs.load().where(_supported).toList();
  late List<ToolbarTool> _shown = _load();

  Set<ToolbarTool>? _removing;

  void _update(List<ToolbarTool> shown) {
    setState(() => _shown = shown);
    ToolbarPrefs.save(shown);
  }

  void _reset() {
    ToolbarPrefs.reset();
    setState(() => _shown = _load());
  }

  void _reorder(int from, int to) {
    final shown = [..._shown];
    shown.insert(to, shown.removeAt(from));
    _update(shown);
  }

  void _toggle(ToolbarTool tool) => setState(() {
    final removing = _removing!;
    if (!removing.remove(tool)) removing.add(tool);
  });

  void _removeSelected() {
    final removing = _removing!;
    _update([
      for (final tool in _shown)
        if (!removing.contains(tool)) tool,
    ]);
    setState(() => _removing = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final removing = _removing;
    final available = [
      for (final tool in ToolbarTool.values)
        if (_supported(tool) && !_shown.contains(tool)) tool,
    ];
    return PopScope(
      canPop: removing == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _removing = null);
      },
      child: MScaffold(
        appBar: removing == null
            ? MAppBar(
                title: Text(l10n.editor.toolbar.settingsTitle),
                actions: [
                  if (_shown.isNotEmpty)
                    MIconButton(
                      tooltip: l10n.editor.toolbar.removeTools,
                      icon: const Icon(LucideIcons.trash2),
                      onPressed: () => setState(() => _removing = {}),
                    ),
                  MMenuButton<_Menu>(
                    tooltip: context.l10n.common.more,
                    onSelected: (_) => _reset(),
                    entries: [
                      MMenuEntry(
                        value: .reset,
                        label: l10n.editor.toolbar.resetDefault,
                        icon: LucideIcons.rotateCcw,
                      ),
                    ],
                    child: const Padding(
                      padding: .all(12),
                      child: Icon(LucideIcons.ellipsisVertical),
                    ),
                  ),
                ],
              )
            : MAppBar(
                leading: MIconButton(
                  icon: const Icon(LucideIcons.x),
                  tooltip: context.l10n.common.close,
                  onPressed: () => setState(() => _removing = null),
                ),
                title: Text(
                  l10n.editor.toolbar.selectedCount(count: removing.length),
                ),
                actions: [
                  MButton(
                    variant: .plain,
                    label: l10n.editor.toolbar.remove,
                    onPressed: removing.isEmpty ? null : _removeSelected,
                  ),
                ],
              ),
        body: Padding(
          padding: const .symmetric(horizontal: 8),
          child: CustomScrollView(
            slivers: [
              MSliverSettingGroup(
                title: l10n.editor.toolbar.preview,
                children: [
                  _Preview(tools: _shown, dimmed: removing ?? const {}),
                ],
              ),
              if (_shown.isNotEmpty)
                MSliverReorderableSettingGroup(
                  title: l10n.editor.toolbar.shownSection,
                  items: _shown,
                  onReorder: _reorder,
                  reorderable: removing == null,
                  itemBuilder: (context, tool, handle) {
                    final selected = removing?.contains(tool) ?? false;
                    return MergeSemantics(
                      child: Semantics(
                        checked: removing == null ? null : selected,
                        enabled: removing == null ? null : true,
                        child: MListTile(
                          semanticButton: false,
                          leading: Icon(tool.icon),
                          title: tool.label(context),
                          onTap: removing == null ? null : () => _toggle(tool),
                          trailing: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 150),
                            child: removing == null
                                ? handle
                                // Same 48 px cell as the drag handle, so
                                // nothing shifts.
                                : SizedBox.square(
                                    dimension: 48,
                                    child: Center(
                                      child: MSelectMark(selected: selected),
                                    ),
                                  ),
                          ),
                          contentPadding: const .only(left: 16, right: 4),
                        ),
                      ),
                    );
                  },
                ),
              if (removing == null && available.isNotEmpty)
                MSliverSettingGroup(
                  title: l10n.editor.toolbar.availableSection,
                  children: [
                    for (final tool in available)
                      MListTile(
                        leading: Icon(tool.icon),
                        title: tool.label(context),
                        trailing: MIconButton(
                          tooltip: l10n.editor.toolbar.addToToolbar,
                          icon: const Icon(LucideIcons.plus),
                          onPressed: () => _update([..._shown, tool]),
                        ),
                        onTap: () => _update([..._shown, tool]),
                        contentPadding: const .only(left: 16, right: 4),
                      ),
                  ],
                ),
              SliverToBoxAdapter(child: SizedBox(height: context.safeBottom)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  final List<ToolbarTool> tools;
  final Set<ToolbarTool> dimmed;

  const _Preview({required this.tools, required this.dimmed});

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    Widget icon(IconData data, {bool dim = false}) => SizedBox.square(
      dimension: 40,
      child: AnimatedOpacity(
        opacity: dim ? 0.3 : 1,
        duration: const Duration(milliseconds: 150),
        child: Icon(data, size: 20, color: colors.text),
      ),
    );
    return Padding(
      padding: const .symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: EdgeFadeScroll(
              child: Row(
                spacing: 2,
                children: [
                  for (final tool in tools)
                    icon(tool.icon, dim: dimmed.contains(tool)),
                ],
              ),
            ),
          ),
          if (tools.isNotEmpty)
            Container(
              width: 1,
              height: 22,
              margin: const .symmetric(horizontal: 4),
              color: colors.divider,
            ),
          icon(LucideIcons.chevronDown),
        ],
      ),
    );
  }
}
