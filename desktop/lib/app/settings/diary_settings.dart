import 'package:intl/intl.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';

import 'settings_page.dart';

class DesktopDiarySettingsPage extends StatefulWidget {
  const DesktopDiarySettingsPage({super.key});

  @override
  State<DesktopDiarySettingsPage> createState() =>
      _DesktopDiarySettingsPageState();
}

class _DesktopDiarySettingsPageState extends State<DesktopDiarySettingsPage> {
  @override
  Widget build(BuildContext context) {
    return DesktopSettingsPage(
      title: context.l10n.desktop.settingsDiaryAndEditor,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: context.l10n.app.diaryPrefsEditor,
          children: [
            DiaryPreferenceTile(
              kv: .firstLineIndent,
              title: context.l10n.app.firstLineIndent,
            ),
            DiaryPreferenceTile(
              kv: .showWritingTime,
              title: context.l10n.app.showWritingTime,
            ),
            DiaryPreferenceTile(
              kv: .showWordCount,
              title: context.l10n.app.showWordCount,
            ),
            SettingsLink(
              title: context.l10n.editor.toolbar.settingsTitle,
              value: context.l10n.desktop.toolCount(count: _load().length),
              onTap: () async {
                await const EditorToolbarSettingRoute().push(context);
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
        MSliverSettingGroup(
          title: context.l10n.app.diaryPrefsWeather,
          children: [
            WeatherPreferenceTile(
              kv: .autoWeather,
              title: context.l10n.app.autoWeather,
              subtitle: context.l10n.app.autoWeatherSubtitle,
            ),
            WeatherPreferenceTile(
              kv: .autoPosition,
              title: context.l10n.app.autoPosition,
              subtitle: context.l10n.app.autoPositionSubtitle,
            ),
            DiaryPreferenceTile(
              kv: .autoNearestPlace,
              title: context.l10n.app.autoNearestPlace,
              subtitle: context.l10n.app.autoNearestPlaceSubtitle,
            ),
          ],
        ),
      ],
    );
  }
}

List<ToolbarTool> _load() =>
    ToolbarPrefs.load().where((tool) => tool != .camera).toList();

class DesktopEditorToolbarSettingsPage extends StatefulWidget {
  const DesktopEditorToolbarSettingsPage({super.key});

  @override
  State<DesktopEditorToolbarSettingsPage> createState() =>
      _DesktopEditorToolbarSettingsPageState();
}

class _DesktopEditorToolbarSettingsPageState
    extends State<DesktopEditorToolbarSettingsPage> {
  List<ToolbarTool> _shown = _load();
  DateTime? _savedAt;
  void _save(List<ToolbarTool> items) {
    ToolbarPrefs.save(items);
    setState(() {
      _shown = items;
      _savedAt = DateTime.now();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final t = context.l10n.editor.toolbar;
    final desktop = context.l10n.desktop;
    final available = ToolbarTool.values
        .where((item) => item != .camera && !_shown.contains(item))
        .toList();
    final indent = MListTile.leadingTextInsetOf(context);
    return DesktopSettingsPage(
      title: t.settingsTitle,
      parents: [desktop.settingsDiaryAndEditor],
      action: MButton(
        label: t.resetDefault,
        variant: .neutral,
        icon: const Icon(LucideIcons.rotateCcw, size: 16),
        onPressed: () {
          ToolbarPrefs.reset();
          setState(() {
            _shown = _load();
            _savedAt = DateTime.now();
          });
        },
      ),
      slivers: [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: .horizontal,
                      child: Row(
                        spacing: 2,
                        children: [
                          for (final tool in _shown)
                            SizedBox.square(
                              dimension: 26,
                              child: Icon(
                                tool.icon,
                                size: 16,
                                color: theme.colors.textMuted,
                                semanticLabel: tool.label(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (_savedAt case final at?)
                    Text(
                      desktop.savedAt(time: DateFormat.Hm('en_US').format(at)),
                      style: theme.typography.bodySmall.textMuted.tabular,
                    ),
                  for (final icon in [LucideIcons.undo2, LucideIcons.redo2])
                    SizedBox.square(
                      dimension: 26,
                      child: Icon(
                        icon,
                        size: 16,
                        color: theme.colors.textMuted.withValues(
                          alpha: theme.states.disabledOpacity,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (_shown.isNotEmpty)
          MSliverReorderableSettingGroup<ToolbarTool>(
            title: t.shownSection,
            reorderable: _shown.length > 1,
            trailing: _shown.length > 1
                ? Text(
                    desktop.sortTools(
                      key: theme.platform == TargetPlatform.macOS
                          ? '⌥'
                          : 'Alt+',
                    ),
                    style: theme.typography.bodySmall.textMuted,
                  )
                : null,
            items: _shown,
            dividerIndent: indent,
            onReorder: (from, to) {
              final items = [..._shown];
              items.insert(to, items.removeAt(from));
              _save(items);
            },
            itemBuilder: (context, item, handle) {
              void remove() => _save([..._shown]..remove(item));
              return SizedBox(
                height: 44,
                child: MListTile(
                  title: item.label(context),
                  leading: Icon(item.icon, size: 16),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  contextMenu: [
                    MMenuEntry(
                      value: item,
                      label: t.remove,
                      icon: LucideIcons.minus,
                      onSelected: remove,
                    ),
                  ],
                  hoverActions: [
                    MIconButton(
                      diameter: 28,
                      tooltip: t.remove,
                      icon: const Icon(LucideIcons.minus, size: 16),
                      onPressed: remove,
                    ),
                  ],
                  trailing: _shown.length > 1 ? handle : null,
                ),
              );
            },
          ),
        if (available.isNotEmpty)
          MSliverSettingGroup(
            title: t.availableSection,
            showLeadingIcons: true,
            dividerIndent: indent,
            trailing: Text(
              desktop.availableTools(count: available.length),
              style: theme.typography.bodySmall.textMuted,
            ),
            children: [
              for (final item in available)
                SizedBox(
                  height: 44,
                  child: MListTile(
                    title: item.label(context),
                    leading: Icon(item.icon, size: 16),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    trailing: Icon(
                      LucideIcons.plus,
                      size: 16,
                      color: theme.colors.textMuted,
                    ),
                    onTap: () => _save([..._shown, item]),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
