import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/window/desktop_tray.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/exit_barrier.dart';
import 'package:moodiary_desktop/app/window/window_bar.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_lock/moodiary_lock.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

import 'commands.dart';
import 'desktop_scope.dart';
import 'media_link.dart';
import 'navigation.dart';

class DesktopWorkspace extends ConsumerStatefulWidget {
  const DesktopWorkspace({
    super.key,
    required this.child,
    required this.router,
    this.trayBackend,
  });

  final GoRouter router;
  final Widget child;
  final DesktopTrayBackend? trayBackend;

  @override
  ConsumerState<DesktopWorkspace> createState() => _DesktopWorkspaceState();
}

class _DesktopWorkspaceState extends ConsumerState<DesktopWorkspace> {
  late final nav = DesktopNavigation(
    clearSearch: () {
      search.unfocus();
      text.clear();
    },
  );
  late final host = DesktopDiaryHost(nav, onOpenSettings: _openSettings);
  final _commandsKey = GlobalKey<DesktopCommandsState>();
  final _frameKey = GlobalKey();
  final _settingsSheet = GlobalKey();
  final _modals = GlobalKey<NavigatorState>();
  final _observer = MBlockingTaskObserver(
    coversTasks: desktopWindow.exitBarrier.coversTasks,
  );
  final _settings = ValueNotifier<({String path, int sequence})?>(null);
  bool _settingsOpen = false;
  final search = FocusNode();
  final text = TextEditingController();
  bool home = false;
  bool gate = true;
  bool _lockGateActive = false;
  ReminderService? _reminderService;
  StreamSubscription<void>? _reminderTapSub;
  DesktopTrayController? _tray;
  VoidCallback? _removeTrayShutdown;
  DesktopTrayState? _pendingTrayState;
  bool _traySyncScheduled = false;
  VoidCallback? _latestSyncNow;

  @override
  void initState() {
    super.initState();
    nav.collapsed = ref.read(
      kvValueProvider(MoodiaryKVs.desktopSidebarCollapsed),
    );
    _initTray();
    widget.router.routerDelegate.addListener(_changed);
    desktopWindow.locked.addListener(_onLockedChanged);
    _bindReminderTaps();
    _changed();
  }

  void _initTray() {
    final backend =
        widget.trayBackend ??
        (Platform.isWindows && desktopWindow.nativeWindow != null
            ? NativeDesktopTrayBackend()
            : null);
    if (backend == null) return;
    final tray = DesktopTrayController(
      backend: backend,
      isWindowHidden: () => !desktopWindow.isVisible,
      showWindow: () => unawaited(desktopWindow.show()),
      newDiary: () {
        if (!desktopWindow.locked.value && !gate) _new();
      },
      syncNow: () {
        if (!desktopWindow.locked.value && !gate) _latestSyncNow?.call();
      },
      lockApp: () {
        if (!desktopWindow.locked.value &&
            !gate &&
            ref.read(appLockEnabledProvider)) {
          desktopWindow.setLocked(true);
        }
      },
      openSettings: () => unawaited(_openSettings(null)),
      requestExit: () => unawaited(desktopWindow.requestExit()),
    );
    _tray = tray;
    _removeTrayShutdown = desktopWindow.addShutdownHook(tray.dispose);
  }

  void _onLockedChanged() {
    _drainReminderTaps();
    if (_tray != null && mounted) {
      final previous = _pendingTrayState;
      if (previous != null) {
        _scheduleTraySync((
          enabled: previous.enabled,
          locked: desktopWindow.locked.value,
          gate: previous.gate,
          appLockEnabled: previous.appLockEnabled,
          syncReady: previous.syncReady,
          syncRunning: previous.syncRunning,
          tooltip: previous.tooltip,
          showWindowLabel: previous.showWindowLabel,
          newDiaryLabel: previous.newDiaryLabel,
          syncNowLabel: previous.syncNowLabel,
          lockAppLabel: previous.lockAppLabel,
          settingsLabel: previous.settingsLabel,
          quitLabel: previous.quitLabel,
        ));
      }
    }
  }

  void _scheduleTraySync(DesktopTrayState state) {
    _pendingTrayState = state;
    if (_tray == null || _traySyncScheduled) return;
    _traySyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _traySyncScheduled = false;
      final pending = _pendingTrayState;
      if (mounted && pending != null) {
        _tray?.sync(pending);
      }
    });
  }

  void _bindReminderTaps() {
    if (_reminderService != null || !ref.read(reminderServiceProvider.exists)) {
      return;
    }
    final service = ref.read(reminderServiceProvider);
    _reminderService = service;
    _reminderTapSub = service.taps.listen((_) {
      if (desktopWindow.isPresented) unawaited(desktopWindow.show());
      _drainReminderTaps();
      WidgetsBinding.instance.ensureVisualUpdate();
    });
  }

  void _drainReminderTaps() {
    final service = _reminderService;
    if (service == null || !service.launchedFromNotification) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          gate ||
          desktopWindow.locked.value ||
          !service.launchedFromNotification) {
        return;
      }
      final createNew = service.tapAction == ReminderTapAction.newDiary;
      var created = false;
      while (service.consumeTap()) {
        if (createNew && !created) {
          created = true;
          _new();
        }
      }
    });
  }

  Map<String, dynamic>? _settingsParams;
  Future<void> _openSettings(
    String? path, {
    Map<String, dynamic>? params,
  }) async {
    if (desktopWindow.locked.value || gate) return;
    if (_settingsOpen && path == null) return;
    _settingsParams = params;
    _settings.value = (
      path: path ?? GeneralRoute.path,
      sequence: (_settings.value?.sequence ?? 0) + 1,
    );
    if (_settingsOpen) return;
    final previous = FocusManager.instance.primaryFocus;
    setState(() => _settingsOpen = true);
    try {
      await MSheet.show<void>(
        _modals.currentState!.overlay!.context,
        width: 820,
        dialogInsets: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        builder: (context) => SizedBox(
          key: _settingsSheet,
          height: clampDouble(
            MediaQuery.sizeOf(context).height - 104,
            520,
            720,
          ),
          child: ValueListenableBuilder(
            valueListenable: _settings,
            builder: (_, request, _) => DesktopSettingsView(
              request: request,
              params: _settingsParams,
              mediaRoutes: desktopMediaRoutes(inSettings: true),
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _settingsOpen = false);
        nav.settingsClosed();
        if (previous?.context != null && previous!.canRequestFocus) {
          previous.requestFocus();
        }
      }
    }
  }

  void _changed() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final routes = widget.router.routerDelegate.currentConfiguration;
      final path = routes.lastOrNull?.matchedLocation ?? routes.uri.path;
      final isLockRoute = path == LockRoute.path;
      if (_lockGateActive != isLockRoute) {
        _lockGateActive = isLockRoute;
        desktopWindow.setLocked(isLockRoute);
      }
      if (gate != isGateRoute(path) || home != (path == DiaryHomeRoute.path)) {
        setState(() {
          gate = isGateRoute(path);
          home = path == DiaryHomeRoute.path;
        });
      }
      _bindReminderTaps();
      _drainReminderTaps();
    });
  }

  @override
  void dispose() {
    _removeTrayShutdown?.call();
    _removeTrayShutdown = null;
    _tray?.dispose();
    _tray = null;
    desktopWindow.locked.removeListener(_onLockedChanged);
    unawaited(_reminderTapSub?.cancel());
    widget.router.routerDelegate.removeListener(_changed);
    _settings.dispose();
    nav.dispose();
    search.dispose();
    text.dispose();
    super.dispose();
  }

  void _root() {
    if (!home) widget.router.go(DiaryHomeRoute.path);
  }

  void _new() {
    _root();
    text.clear();
    search.unfocus();
    nav.create();
  }

  void _search() {
    if (nav.diariesEmpty) return;
    _root();
    search.requestFocus();
    text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: text.text.length,
    );
  }

  bool get _graph =>
      home && !nav.results && nav.section == .diaries && nav.graphVisible;
  bool get _diaries =>
      home && !nav.results && nav.section == .diaries && !nav.graphVisible;
  bool get _calendar =>
      home && !nav.results && nav.section == .calendar && !nav.calendarYear;
  bool get _insights => home && !nav.results && nav.section == .insights;
  bool get _media => home && !nav.results && nav.section == .media;
  bool get _assistant => home && !nav.results && nav.section == .assistant;

  void _sidebar() {
    if (MediaQuery.sizeOf(context).width < sidebarBreakpoint) {
      nav.showDrawer(nav.drawer == .sidebar ? null : .sidebar);
    } else {
      nav.toggleSidebar();
      MoodiaryKVs.desktopSidebarCollapsed.set(nav.collapsed);
    }
  }

  void _metadata() {
    if (_graph) return nav.toggleGraphDetails();
    if (_calendar) return nav.toggleCalendarDetails();
    if (_insights) return nav.toggleInsightDetails();
    if (_media) {
      const key = MoodiaryKVs.desktopMediaDetails;
      key.set(!ref.read(kvValueProvider(key)));
      return;
    }
    if (!_diaries || nav.diariesEmpty) return;
    final close = nav.drawer == .details;
    if (MediaQuery.sizeOf(context).width < detailsBreakpoint) {
      if (nav.hasSelectedDiary && !close) {
        nav.showDrawer(.details);
      } else if (close) {
        nav.showDrawer(null);
      }
      return;
    }
    const key = MoodiaryKVs.desktopMetadataVisible;
    key.set(!ref.read(kvValueProvider(key)));
  }

  Widget _sidebarButton(BuildContext context, {required bool narrow}) {
    final theme = context.theme;
    return MIconButton(
      size: .sm,
      icon: const Icon(LucideIcons.panelLeft, size: 16),
      foregroundColor: theme.colors.textMuted,
      tooltip: context.l10n.desktop.sidebar,
      tone: narrow && nav.drawer == .sidebar ? .selected : .plain,
      shortcut: MKeys.primary(
        LogicalKeyboardKey.keyB,
        shift: true,
        platform: theme.platform,
      ),
      onPressed: _sidebar,
    );
  }

  Widget _appMenuButton(
    BuildContext context, {
    required VoidCallback syncNow,
    required VoidCallback? toggleList,
    required bool showDetailsToggle,
    required bool appLockEnabled,
  }) {
    final theme = context.theme;
    final platform = theme.platform;
    SingleActivator key(LogicalKeyboardKey k, {bool shift = false}) =>
        MKeys.primary(k, shift: shift, platform: platform);
    return Builder(
      builder: (buttonContext) => MIconButton(
        size: .sm,
        icon: const Icon(LucideIcons.menu, size: 16),
        foregroundColor: theme.colors.textMuted,
        tooltip: context.l10n.desktop.appMenuTooltip,
        onPressed: () {
          final l10n = context.l10n;
          final commands = _commandsKey.currentState;
          unawaited(
            MMenu.show<String>(
              buttonContext,
              entries: [
                MMenuEntry(
                  value: 'new',
                  label: l10n.app.homePageAddDiaryButton,
                  icon: LucideIcons.squarePen,
                  shortcut: key(LogicalKeyboardKey.keyN),
                  onSelected: _new,
                ),
                const MMenuDivider(),
                MMenuEntry(
                  value: 'file',
                  label: l10n.media.typeFile,
                  icon: LucideIcons.folder,
                  submenu: [
                    MMenuEntry(
                      value: 'sync',
                      label: l10n.sync.syncNow,
                      icon: LucideIcons.refreshCw,
                      shortcut: key(LogicalKeyboardKey.keyS, shift: true),
                      onSelected: syncNow,
                    ),
                    MMenuEntry(
                      value: 'export',
                      label: l10n.export.pageTitle,
                      icon: LucideIcons.arrowLeftRight,
                      shortcut: key(LogicalKeyboardKey.keyE, shift: true),
                      onSelected: () => _openSettings(ExportRoute.path),
                    ),
                    MMenuEntry(
                      value: 'import',
                      label: l10n.export.importMarkdown,
                      icon: LucideIcons.fileInput,
                      onSelected: () => _openSettings(ImportMarkdownRoute.path),
                    ),
                    MMenuEntry(
                      value: 'restore',
                      label: l10n.export.restoreFromBackup,
                      icon: LucideIcons.rotateCcw,
                      onSelected: () => restoreBackup(
                        _frameKey.currentContext!,
                        ref,
                        desktop: true,
                      ),
                    ),
                    const MMenuDivider(),
                    MMenuEntry(
                      value: 'lan-send',
                      label: l10n.sync.lanSendTitle,
                      icon: LucideIcons.upload,
                      onSelected: () => unawaited(commands?.openLanSend()),
                    ),
                    MMenuEntry(
                      value: 'lan-receive',
                      label: l10n.sync.lanReceiveTitle,
                      icon: LucideIcons.download,
                      onSelected: () => _openSettings(LanReceiveRoute.path),
                    ),
                  ],
                ),
                MMenuEntry(
                  value: 'view',
                  label: l10n.desktop.viewMenu,
                  icon: LucideIcons.panelLeft,
                  submenu: [
                    MMenuEntry(
                      value: 'sidebar',
                      label: l10n.desktop.sidebar,
                      icon: LucideIcons.panelLeft,
                      shortcut: key(LogicalKeyboardKey.keyB, shift: true),
                      onSelected: _sidebar,
                    ),
                    MMenuEntry(
                      value: 'list',
                      label: l10n.desktop.toggleList,
                      icon: LucideIcons.columns2,
                      shortcut: key(LogicalKeyboardKey.backslash),
                      enabled: toggleList != null,
                      onSelected: toggleList,
                    ),
                    MMenuEntry(
                      value: 'details',
                      label: l10n.desktop.toggleMetadata,
                      icon: LucideIcons.panelRight,
                      shortcut: key(LogicalKeyboardKey.keyI, shift: true),
                      enabled: showDetailsToggle,
                      onSelected: showDetailsToggle ? _metadata : null,
                    ),
                    MMenuEntry(
                      value: 'graph',
                      label: l10n.diary.knowledgeGraph,
                      icon: LucideIcons.network,
                      shortcut: key(LogicalKeyboardKey.keyG),
                      onSelected: nav.showGraph,
                    ),
                    const MMenuDivider(),
                    MMenuEntry(
                      value: 'fullscreen',
                      label: l10n.desktop.toggleFullScreen,
                      icon: LucideIcons.maximize2,
                      shortcut: const SingleActivator(LogicalKeyboardKey.f11),
                      onSelected: desktopWindow.toggleFullScreen,
                    ),
                  ],
                ),
                MMenuEntry(
                  value: 'help',
                  label: l10n.desktop.help,
                  icon: LucideIcons.circleHelp,
                  submenu: [
                    MMenuEntry(
                      value: 'shortcuts',
                      label: l10n.desktop.shortcuts,
                      icon: LucideIcons.keyboard,
                      shortcut: key(LogicalKeyboardKey.slash),
                      onSelected: () => unawaited(commands?.showShortcuts()),
                    ),
                    MMenuEntry(
                      value: 'docs',
                      label: l10n.desktop.documentation,
                      icon: LucideIcons.bookOpen,
                      shortcut: const SingleActivator(LogicalKeyboardKey.f1),
                      onSelected: () => unawaited(commands?.openDocs()),
                    ),
                    MMenuEntry(
                      value: 'data-folder',
                      label: l10n.desktop.showDataExplorer,
                      icon: LucideIcons.folderOpen,
                      onSelected: () => unawaited(commands?.openDataFolder()),
                    ),
                    const MMenuDivider(),
                    MMenuEntry(
                      value: 'feedback',
                      label: l10n.desktop.feedback,
                      icon: LucideIcons.bug,
                      onSelected: () => unawaited(commands?.openFeedback()),
                    ),
                  ],
                ),
                const MMenuDivider(),
                MMenuEntry(
                  value: 'settings',
                  label: l10n.desktop.settingsMenu,
                  icon: LucideIcons.settings,
                  shortcut: key(LogicalKeyboardKey.comma),
                  onSelected: () => _openSettings(null),
                ),
                if (appLockEnabled)
                  MMenuEntry(
                    value: 'lock',
                    label: l10n.desktop.lockNow,
                    icon: LucideIcons.lockKeyhole,
                    shortcut: key(LogicalKeyboardKey.keyL, shift: true),
                    onSelected: () => desktopWindow.setLocked(true),
                  ),
                const MMenuDivider(),
                MMenuEntry(
                  value: 'quit',
                  label: l10n.desktop.trayQuit,
                  icon: LucideIcons.logOut,
                  onSelected: () => unawaited(desktopWindow.requestExit()),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  MWindowBarLeadingRegion? _leadingRegion(
    BuildContext context, {
    required bool showSidebar,
  }) {
    if (!showSidebar) return null;
    final theme = context.theme;
    final colors = theme.colors;
    final width = MediaQuery.sizeOf(context).width;
    final rail = isDesktopSidebarRail(width, collapsed: nav.collapsed);
    // Covers the sidebar and its divider so both lines share a pixel column.
    final regionWidth =
        (rail ? MNavRail.width : MSidebar.width) + MDivider.strokeOf(context);
    return MWindowBarLeadingRegion(
      width: regionWidth,
      color: colors.fillSubtle,
      showDivider: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final platform = theme.platform;
    final enabled = ref.watch(appLockEnabledProvider);
    final minutes = ref.watch(kvValueProvider(MoodiaryKVs.desktopLockMinutes));
    final mediaDetails = ref.watch(
      kvValueProvider(MoodiaryKVs.desktopMediaDetails),
    );
    final metadataVisible = ref.watch(
      kvValueProvider(MoodiaryKVs.desktopMetadataVisible),
    );
    if (_tray != null) {
      final closeBehavior = DesktopCloseBehavior.fromValue(
        ref.watch(kvValueProvider(MoodiaryKVs.desktopCloseBehavior)),
      );
      final trayEnabled =
          platform == TargetPlatform.windows && closeBehavior == .tray;
      final syncRunning =
          trayEnabled && ref.watch(syncControllerProvider).isRunning;
      final syncReady =
          trayEnabled &&
          (syncRunning ||
              ref.watch(syncBackendReadyProvider).asData?.value == true);
      final t = context.l10n;
      _scheduleTraySync((
        enabled: trayEnabled,
        locked: desktopWindow.locked.value,
        gate: gate,
        appLockEnabled: enabled,
        syncReady: syncReady,
        syncRunning: syncRunning,
        tooltip: t.common.appName,
        showWindowLabel: t.desktop.trayShowWindow,
        newDiaryLabel: t.desktop.trayNewDiary,
        syncNowLabel: t.desktop.traySyncNow,
        lockAppLabel: t.desktop.trayLockApp,
        settingsLabel: t.desktop.traySettings,
        quitLabel: t.desktop.trayQuit,
      ));
    }
    final searchShortcut = MKeys.label(
      MKeys.primary(LogicalKeyboardKey.keyK, platform: platform),
      platform: platform,
    );
    return ExitInputGuard(
      barrier: desktopWindow.exitBarrier,
      child: DesktopIdleLock(
        timeout: enabled && !gate
            ? Duration(minutes: idleLockMinutes(minutes))
            : null,
        lockedNotifier: desktopWindow.locked,
        fromSleepNotifier: desktopWindow.lockFromSleep,
        onLockedChanged: (value) => desktopWindow.setLocked(value),
        lockFrameBuilder: (_, lockView) =>
            WindowFrame(showDivider: false, child: lockView),
        child: ValueListenableBuilder(
          valueListenable: desktopWindow.exitBarrier.blocked,
          builder: (context, blocked, _) {
            final active =
                !gate && TickerMode.valuesOf(context).enabled && !blocked;
            return ListenableBuilder(
              listenable: nav,
              builder: (context, _) {
                final width = MediaQuery.sizeOf(context).width;
                final narrow = width < sidebarBreakpoint;
                final overlay = width < detailsBreakpoint;
                if ((nav.drawer == .sidebar && !narrow) ||
                    (nav.drawer == .details && !overlay)) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) nav.showDrawer(null);
                  });
                }
                final hideSearchAndDetails = nav.diariesEmpty;
                final showDetailsToggle =
                    _graph ||
                    _calendar ||
                    _insights ||
                    _media ||
                    (_diaries && !hideSearchAndDetails);
                final detailsActive = _graph
                    ? nav.graphDetails
                    : _calendar
                    ? nav.calendarDetails
                    : _insights
                    ? nav.insightDetails
                    : _media
                    ? mediaDetails
                    : (overlay ? nav.drawer == .details : metadataVisible) &&
                          nav.hasSelectedDiary &&
                          _diaries;
                final toggleList = _assistant
                    ? nav.toggleAssistantList
                    : (_diaries &&
                          !hideSearchAndDetails &&
                          nav.canToggleDiaryList)
                    ? nav.toggleList
                    : null;
                void syncNow() {
                  final anchor = _frameKey.currentContext;
                  if (anchor == null ||
                      ref.read(syncControllerProvider).isRunning ||
                      ref.read(syncOperationGuardProvider).isBusy) {
                    return;
                  }
                  switch (ref.read(syncBackendReadyProvider).asData?.value) {
                    case null:
                      return;
                    case false:
                      _openSettings(BackupSyncRoute.path);
                    case true:
                      syncDesktopNow(anchor, ref, desktopWindow.canDeliver);
                  }
                }

                _latestSyncNow = syncNow;

                final frame = WindowFrame(
                  showDivider: active,
                  leadingRegion: _leadingRegion(
                    context,
                    showSidebar: active && home,
                  ),
                  leadingMenu: active && platform == TargetPlatform.windows
                      ? _appMenuButton(
                          context,
                          syncNow: syncNow,
                          toggleList: toggleList,
                          showDetailsToggle: showDetailsToggle,
                          appLockEnabled: enabled,
                        )
                      : null,
                  leadingAction: active && home
                      ? _sidebarButton(context, narrow: narrow)
                      : null,
                  center: !active || hideSearchAndDetails
                      ? null
                      : SizedBox(
                          width: narrow ? 256 : 360,
                          child: DesktopSearchField(
                            controller: text,
                            focus: search,
                            shortcut: searchShortcut,
                            onOpen: _root,
                          ),
                        ),
                  actions: !active
                      ? const []
                      : [
                          DesktopSyncStatusButton(
                            onSettings: _openSettings,
                            canPrompt: desktopWindow.canDeliver,
                          ),
                          if (showDetailsToggle)
                            MIconButton(
                              icon: const Icon(LucideIcons.panelRight),
                              tone: detailsActive ? .selected : .plain,
                              foregroundColor: colors.text,
                              tooltip: context.l10n.common.detailsPane,
                              shortcut: MKeys.primary(
                                LogicalKeyboardKey.keyI,
                                shift: true,
                                platform: platform,
                              ),
                              onPressed: _metadata,
                            ),
                        ],
                  child: FileDropRegion(
                    accepts: (_) => active && home && !_settingsOpen,
                    preview: desktopImportDropPreview,
                    onFiles: (paths) {
                      if (!DropKind.canImport(paths)) {
                        toast.info(
                          message: DropKind.editorFiles(paths)
                              ? context.l10n.export.dropToEditor
                              : context.l10n.export.dropHint,
                        );
                      } else if (DropKind.of(paths.first) == .backup) {
                        unawaited(
                          restoreBackup(
                            _frameKey.currentContext!,
                            ref,
                            desktop: true,
                            dropped: paths.single,
                          ),
                        );
                      } else {
                        unawaited(
                          _openSettings(
                            ImportMarkdownRoute.path,
                            params: ImportMarkdownRoute(filePaths: paths)
                                .params,
                          ),
                        );
                      }
                    },
                    child: widget.child,
                  ),
                );

                final window = CallbackShortcuts(
                  key: _frameKey,
                  bindings: {
                    if (active && !_settingsOpen)
                      desktopSyncShortcut(platform): syncNow,
                  },
                  child: frame,
                );
                final diaries = _diaries;
                final editor = diaries && nav.hasSelectedDiary;
                return DesktopCommands(
                  key: _commandsKey,
                  enabled: active,
                  settingsOpen: _settingsOpen,
                  modalNavigator: _modals,
                  settingsSheet: _settingsSheet,
                  close: desktopWindow.requestClose,
                  lock: enabled ? () => desktopWindow.setLocked(true) : null,
                  sync: syncNow,
                  restore: () => restoreBackup(
                    _frameKey.currentContext!,
                    ref,
                    desktop: true,
                  ),
                  graph: nav.showGraph,
                  editor: editor
                      ? (command) => host.editor.current?.execute(command)
                      : null,
                  recycle: editor
                      ? () {
                          if (!search.hasFocus) {
                            host.entries.current?.recycleCurrent();
                          }
                        }
                      : null,
                  selectEntries: () =>
                      diaries &&
                      !search.hasFocus &&
                      (host.entries.current?.selectAll() ?? false),
                  calendarToday:
                      home && nav.section == .calendar && !nav.results
                      ? () {
                          if (!search.hasFocus) host.calendar.current?.today();
                        }
                      : null,
                  create: _new,
                  search: () {
                    final commands = host.editor.current;
                    if (editor &&
                        commands != null &&
                        commands.hasTextSelection()) {
                      commands.execute(.search);
                    } else {
                      _search();
                    }
                  },
                  find:
                      home &&
                          !nav.results &&
                          const {
                            DesktopSection.categories,
                            DesktopSection.tags,
                            DesktopSection.places,
                          }.contains(nav.section)
                      ? nav.findInSection
                      : null,
                  navigate: (section) {
                    _root();
                    nav.select(section);
                  },
                  settings: _openSettings,
                  theme: (mode) => ref
                      .read(appSettingsControllerProvider.notifier)
                      .setThemeMode(mode),
                  dismissDrawer: nav.drawer == null
                      ? null
                      : () => nav.showDrawer(null),
                  toggleSidebar: _sidebar,
                  toggleList: toggleList,
                  toggleMetadata: _metadata,
                  toggleFullScreen: desktopWindow.toggleFullScreen,
                  child: DesktopScope(
                    host: host,
                    child: MToastHost(
                      navigatorKey: _modals,
                      obscured: _lockGateActive,
                      child: WindowSafeArea(
                        child: Navigator(
                          key: _modals,
                          observers: [_observer],
                          onDidRemovePage: (_) {},
                          pages: [MPage<void>(child: window)],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
