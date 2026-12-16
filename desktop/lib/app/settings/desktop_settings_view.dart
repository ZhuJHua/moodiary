import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

import '../window/desktop_window.dart';
import '../window/image_transfer.dart';
import '../window/window_events.g.dart';
import 'about_settings.dart';
import 'appearance_settings.dart';
import 'diary_settings.dart';
import 'privacy_settings.dart';
import 'reminder_settings.dart';
import 'storage_settings.dart';

/// Owns its router and navigator. Callers can request a category without
/// installing settings routes in the host window.
class DesktopSettingsView extends StatefulWidget {
  const DesktopSettingsView({
    super.key,
    this.request,
    this.importPath,
    this.mediaRoutes = const [],
    this.biometricsSupported,
  });

  final ({String path, int sequence})? request;
  final String? importPath;
  final List<RouteBase> mediaRoutes;
  final bool? biometricsSupported;

  static const appearance = '/setting/appearance';
  static const privacy = '/setting/privacy';

  @override
  State<DesktopSettingsView> createState() => _DesktopSettingsViewState();
}

class _DesktopSettingsViewState extends State<DesktopSettingsView> {
  late String _activePath =
      widget.request?.path ?? DesktopSettingsView.appearance;

  late final router = GoRouter(
    initialLocation: _rootFor(_activePath),
    overridePlatformDefaultLocation: true,
    requestFocus: false,
    routes: [
      moodiaryRoute(
        path: DesktopSettingsView.appearance,
        builder: (_, _) => const DesktopAppearanceSettingsPage(),
      ),
      moodiaryRoute(
        path: AboutRoute.path,
        builder: (_, _) => const DesktopAboutSettingsPage(),
      ),
      moodiaryRoute(
        path: DesktopSettingsView.privacy,
        builder: (_, _) => DesktopPrivacySettingsPage(
          biometricsSupported: widget.biometricsSupported,
        ),
      ),
      moodiaryRoute(
        path: DiarySettingRoute.path,
        builder: (_, _) => const DesktopDiarySettingsPage(),
      ),
      moodiaryRoute(
        path: StorageRoute.path,
        builder: (_, _) => const DesktopStorageSettingsPage(),
      ),
      moodiaryRoute(
        path: LicensesRoute.path,
        builder: (_, state) => DesktopLicensesSettingsPage(
          version: state.params['version'] as String? ?? '',
        ),
      ),
      moodiaryRoute(
        path: AccentRoute.path,
        builder: (_, _) => const DesktopAccentSettingsPage(),
      ),
      moodiaryRoute(
        path: FontRoute.path,
        builder: (_, _) => const DesktopFontSettingsPage(),
      ),
      moodiaryRoute(
        path: ServicesRoute.path,
        builder: (_, _) => const ServicesPage(),
      ),
      moodiaryRoute(
        path: EditorToolbarSettingRoute.path,
        builder: (_, _) => const DesktopEditorToolbarSettingsPage(),
      ),
      ...desktopSyncRoutes(),
      ...desktopExportRoutes(
        files: DesktopExportFiles(
          canDeliver: () => !desktopWindow.locked.value,
          pickFolder: () async =>
              (await FilePicker.pickDirectory())?.toFilePath(),
          publish: WindowHost().publishExport,
        ),
        dropBuilder: (child, onFiles) =>
            ImageDropRegion(onFiles: onFiles, child: child),
      ),
      ...assistantRoutes(),
      ...mcpRoutes(),
      moodiaryRoute(
        path: ReminderRoute.path,
        builder: (_, _) => const DesktopReminderSettingsPage(),
      ),
      ...widget.mediaRoutes,
      ...diaryRoutes(),
    ],
  );

  String _categoryFor(String path) {
    if (path == AccentRoute.path || path == FontRoute.path) {
      return DesktopSettingsView.appearance;
    }
    if (path == EditorToolbarSettingRoute.path) {
      return DiarySettingRoute.path;
    }
    if (path == LanReceiveRoute.path ||
        path == LanSendRoute.path ||
        path == SyncLogRoute.path) {
      return BackupSyncRoute.path;
    }
    if (path == ImportMarkdownRoute.path || path == ExportFormatRoute.path) {
      return ExportRoute.path;
    }
    if (path == LicensesRoute.path) {
      return AboutRoute.path;
    }
    return path;
  }

  String _rootFor(String path) => switch (path) {
    LanSendRoute.path ||
    LanReceiveRoute.path ||
    SyncLogRoute.path => BackupSyncRoute.path,
    ImportMarkdownRoute.path => ExportRoute.path,
    _ => path,
  };

  @override
  void initState() {
    super.initState();
    _pushRequestedChild();
  }

  void _pushRequestedChild() {
    final path = _activePath;
    if (path == _rootFor(path)) return;
    final request = widget.request;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.request == request && _activePath == path) {
        router.push(
          path,
          extra: path == ImportMarkdownRoute.path
              ? ImportMarkdownRoute(filePath: widget.importPath).params
              : null,
        );
      }
    });
  }

  @override
  void didUpdateWidget(DesktopSettingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.request != null && oldWidget.request != widget.request) {
      _activePath = widget.request!.path;
      router.go(_rootFor(_activePath));
      _pushRequestedChild();
    }
  }

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final colors = context.theme.colors;
    final selectedCategory = _categoryFor(_activePath);
    final categories = {
      DesktopSettingsView.appearance: (
        t.desktop.settingsAppearance,
        LucideIcons.palette,
      ),
      DiarySettingRoute.path: (
        t.desktop.settingsDiaryAndEditor,
        LucideIcons.notebookPen,
      ),
      ReminderRoute.path: (t.desktop.reminders, LucideIcons.bell),
      DesktopSettingsView.privacy: (
        t.desktop.settingsPrivacyAndLock,
        LucideIcons.lockKeyhole,
      ),
      AssistantSettingRoute.path: (
        t.app.servicesAssistant,
        LucideIcons.sparkles,
      ),
      McpRoute.path: (t.app.mcpPageTitle, LucideIcons.plug),
      ServicesRoute.path: (t.app.services, LucideIcons.waypoints),
      BackupSyncRoute.path: (
        t.desktop.settingsSyncAndBackup,
        LucideIcons.refreshCw,
      ),
      ExportRoute.path: (t.export.pageTitle, LucideIcons.arrowLeftRight),
      StorageRoute.path: (t.storage.title, LucideIcons.hardDrive),
      AboutRoute.path: (t.app.about, LucideIcons.info),
    };
    final sections = {
      DesktopSettingsView.appearance: t.desktop.preferences,
      AssistantSettingRoute.path: t.desktop.smartServices,
      BackupSyncRoute.path: t.app.sectionData,
    };
    Widget category(String path) => _SettingsCategoryRow(
      icon: categories[path]!.$2,
      label: categories[path]!.$1,
      selected: path == selectedCategory,
      onTap: () {
        setState(() => _activePath = path);
        router.go(path);
      },
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (router.canPop()) {
            router.pop();
          } else {
            Navigator.of(context).maybePop();
          }
        },
        if (context.theme.platform == TargetPlatform.macOS)
          const SingleActivator(LogicalKeyboardKey.bracketLeft, meta: true):
              _back
        else
          const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): _back,
      },
      child: Focus(
        autofocus: true,
        child: ColoredBox(
          color: colors.background,
          child: Row(
            children: [
              SizedBox(
                width: 200 - MDivider.strokeOf(context),
                child: ColoredBox(
                  color: colors.fillSubtle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 56,
                        alignment: AlignmentDirectional.centerStart,
                        padding: const EdgeInsetsDirectional.only(start: 16),
                        child: Text(
                          t.app.settingsTitle,
                          style: context
                              .theme
                              .typography
                              .bodyMedium
                              .emphasized
                              .text,
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          primary: false,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          children: [
                            for (final path in categories.keys.where(
                              (p) => p != AboutRoute.path,
                            )) ...[
                              if (sections[path] case final heading?)
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    8,
                                    path == DesktopSettingsView.appearance
                                        ? 4
                                        : 15,
                                    8,
                                    6,
                                  ),
                                  child: Text(
                                    heading,
                                    style: context
                                        .theme
                                        .typography
                                        .labelSmall
                                        .textMuted,
                                  ),
                                ),
                              category(path),
                              const SizedBox(height: 3),
                            ],
                          ],
                        ),
                      ),
                      const MDivider(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 11, 8, 12),
                        child: category(AboutRoute.path),
                      ),
                    ],
                  ),
                ),
              ),
              const MDivider.vertical(),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    HeroControllerScope.none(
                      child: Router(
                        routeInformationProvider:
                            router.routeInformationProvider,
                        routeInformationParser: router.routeInformationParser,
                        routerDelegate: router.routerDelegate,
                      ),
                    ),
                    PositionedDirectional(
                      top: _legacy ? 6 : 12,
                      end: _legacy ? 8 : 24,
                      child: MIconButton(
                        diameter: _legacy ? 28 : 32,
                        icon: const Icon(LucideIcons.x, size: 16),
                        tooltip: t.common.close,
                        shortcut: const SingleActivator(
                          LogicalKeyboardKey.escape,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _legacy => !{
    DesktopSettingsView.appearance,
    DesktopSettingsView.privacy,
    DiarySettingRoute.path,
    ReminderRoute.path,
    StorageRoute.path,
    BackupSyncRoute.path,
    ExportRoute.path,
    AboutRoute.path,
  }.contains(_categoryFor(_activePath));

  void _back() {
    if (router.canPop()) router.pop();
  }
}

class _SettingsCategoryRow extends StatelessWidget {
  const _SettingsCategoryRow({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final radius = BorderRadius.circular(MuiRadius.forHeight(32));

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: MInkWell(
        borderRadius: radius,
        backgroundColor: selected ? colors.selected : null,
        hoverColor: selected ? colors.selected : colors.fill,
        pressedColor: selected ? colors.selected : colors.fillHover,
        onTap: onTap,
        child: SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              spacing: 8,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? colors.onSelected : colors.textMuted,
                ),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: selected
                        ? typography.labelLarge.withColor(colors.onSelected)
                        : typography.bodyMedium.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
