import 'package:flutter/services.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_local_ai/moodiary_local_ai.dart';
import 'package:moodiary_lock/moodiary_lock.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

import '../window/desktop_window.dart';
import 'about_settings.dart';
import 'appearance_settings.dart';
import 'general_settings.dart';

/// Owns its router, so no settings routes land in the host window.
class DesktopSettingsView extends StatefulWidget {
  const DesktopSettingsView({
    super.key,
    this.request,
    this.params,
    this.mediaRoutes = const [],
    this.biometricsSupported,
    this.pickDirectory = FileDelivery.pickDirectory,
  });

  final ({String path, int sequence})? request;
  final Map<String, dynamic>? params;
  final List<RouteBase> mediaRoutes;
  final bool? biometricsSupported;
  final Future<String?> Function() pickDirectory;

  @override
  State<DesktopSettingsView> createState() => _DesktopSettingsViewState();
}

class _DesktopSettingsViewState extends State<DesktopSettingsView> {
  late String _activePath = widget.request?.path ?? GeneralRoute.path;

  late final router = GoRouter(
    initialLocation: _trail(_activePath).first,
    overridePlatformDefaultLocation: true,
    requestFocus: false,
    routes: [
      moodiaryRoute(
        path: GeneralRoute.path,
        builder: (_, _) => const DesktopGeneralSettingsPage(),
      ),
      moodiaryRoute(
        path: AppearanceRoute.path,
        builder: (_, _) => const DesktopAppearanceSettingsPage(),
      ),
      moodiaryRoute(
        path: AboutRoute.path,
        builder: (_, _) => const DesktopAboutSettingsPage(),
      ),
      moodiaryRoute(
        path: PrivacyRoute.path,
        builder: (_, _) => DesktopPrivacySettingsPage(
          biometricsSupported: widget.biometricsSupported,
        ),
      ),
      moodiaryRoute(
        path: DiarySettingRoute.path,
        builder: (_, _) => DesktopDiarySettingsPage(
          search: DesktopSearchSettings(
            onOpenModels: () => setState(() => _open(LocalModelsRoute.path)),
          ),
        ),
      ),
      moodiaryRoute(
        path: StorageRoute.path,
        builder: (_, _) => const DesktopStoragePage(),
      ),
      moodiaryRoute(
        path: LicensesRoute.path,
        builder: (_, state) => DesktopLicenseListSettingsPage(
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
        path: EditorToolbarSettingRoute.path,
        builder: (_, _) => const DesktopEditorToolbarSettingsPage(),
      ),
      ...desktopSyncRoutes(),
      ...desktopExportRoutes(
        files: DesktopExportFiles(
          canDeliver: desktopWindow.canDeliver,
          pickFolder: widget.pickDirectory,
        ),
      ),
      ...desktopAssistantRoutes(),
      ...desktopLocalAiRoutes(),
      ...desktopMcpRoutes(),
      moodiaryRoute(
        path: ReminderRoute.path,
        builder: (_, _) => const DesktopReminderSettingsPage(),
      ),
      ...widget.mediaRoutes,
    ],
  );

  static const _parents = {
    AccentRoute.path: AppearanceRoute.path,
    FontRoute.path: AppearanceRoute.path,
    EditorToolbarSettingRoute.path: DiarySettingRoute.path,
    AssistantNotesRoute.path: AssistantSettingRoute.path,
    AssistantToolsRoute.path: AssistantSettingRoute.path,
    AssistantMemoriesRoute.path: AssistantSettingRoute.path,
    AssistantProvidersRoute.path: AssistantSettingRoute.path,
    LocalModelsRoute.path: AssistantProvidersRoute.path,
    AssistantProviderPickerRoute.path: AssistantProvidersRoute.path,
    AssistantProviderEditRoute.path: AssistantProvidersRoute.path,
    LanSendRoute.path: BackupSyncRoute.path,
    LanReceiveRoute.path: BackupSyncRoute.path,
    SyncLogRoute.path: BackupSyncRoute.path,
    ImportMarkdownRoute.path: ExportRoute.path,
    ExportFormatRoute.path: ExportRoute.path,
    LicensesRoute.path: AboutRoute.path,
  };

  /// [path] and the pages above it, top first.
  static List<String> _trail(String path) => [
    if (_parents[path] case final parent?) ..._trail(parent),
    path,
  ];

  @override
  void initState() {
    super.initState();
    _pushRequestedChild();
  }

  void _open(String path) {
    _activePath = path;
    router.go(_trail(path).first);
    _pushRequestedChild();
  }

  void _pushRequestedChild() {
    final path = _activePath;
    final request = widget.request;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.request == request && _activePath == path) {
        for (final page in _trail(path).skip(1)) {
          router.push(page, extra: page == path ? widget.params : null);
        }
      }
    });
  }

  @override
  void didUpdateWidget(DesktopSettingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.request != null && oldWidget.request != widget.request) {
      _open(widget.request!.path);
    }
  }

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final selectedCategory = _trail(_activePath).first;
    final categories = {
      GeneralRoute.path: (
        context.l10n.app.settingsGeneral,
        LucideIcons.slidersHorizontal,
      ),
      AppearanceRoute.path: (
        context.l10n.app.settingsAppearance,
        LucideIcons.palette,
      ),
      DiarySettingRoute.path: (
        context.l10n.app.settingsDiaryAndEditor,
        LucideIcons.notebookPen,
      ),
      ReminderRoute.path: (
        context.l10n.reminder.sectionTitle,
        LucideIcons.bell,
      ),
      PrivacyRoute.path: (
        context.l10n.app.settingsPrivacyAndLock,
        LucideIcons.lockKeyhole,
      ),
      AssistantSettingRoute.path: (
        context.l10n.app.servicesAssistant,
        LucideIcons.sparkles,
      ),
      McpRoute.path: (context.l10n.app.mcpPageTitle, LucideIcons.plug),
      ServicesRoute.path: (context.l10n.app.services, LucideIcons.waypoints),
      BackupSyncRoute.path: (
        context.l10n.app.settingsSyncAndBackup,
        LucideIcons.refreshCw,
      ),
      ExportRoute.path: (
        context.l10n.export.pageTitle,
        LucideIcons.arrowLeftRight,
      ),
      StorageRoute.path: (context.l10n.storage.title, LucideIcons.hardDrive),
      AboutRoute.path: (context.l10n.app.about, LucideIcons.info),
    };
    final sections = {
      GeneralRoute.path: context.l10n.app.sectionPreferences,
      AssistantSettingRoute.path: context.l10n.app.sectionSmartServices,
      BackupSyncRoute.path: context.l10n.app.sectionData,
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
    final platform = context.theme.platform;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (router.canPop()) {
            router.pop();
          } else {
            Navigator.of(context).maybePop();
          }
        },
        MKeys.primary(LogicalKeyboardKey.bracketLeft, platform: platform):
            _back,
        if (platform == TargetPlatform.windows)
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
                          context.l10n.app.settingsTitle,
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
                                    path == GeneralRoute.path ? 4 : 15,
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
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
                      top: 12,
                      end: 24,
                      child: MIconButton(
                        diameter: 32,
                        icon: const Icon(LucideIcons.x, size: 16),
                        tooltip: context.l10n.common.close,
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
