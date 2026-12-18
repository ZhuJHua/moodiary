import 'dart:async';

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/exit_barrier.dart';
import 'package:moodiary_desktop/app/window/image_transfer.dart';
import 'package:moodiary_desktop/app/window/window_bar.dart';
import 'package:moodiary_export/moodiary_export.dart' show restoreBackup;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'commands.dart';
import 'desktop_dates.dart';
import 'file_drop.dart';
import 'idle_lock.dart';
import 'media_link.dart';
import 'navigation.dart';
import 'search_page.dart';

part 'desktop_sync_status.dart';
part 'desktop_workspace.g.dart';

class DesktopWorkspace extends ConsumerStatefulWidget {
  const DesktopWorkspace({
    super.key,
    required this.child,
    required this.router,
  });

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<DesktopWorkspace> createState() => _DesktopWorkspaceState();
}

class _DesktopWorkspaceState extends ConsumerState<DesktopWorkspace> {
  late final nav = DesktopNavigation(
    onOpenSettings: _openSettings,
    onAssistantSettings: _openSettings,
  );
  final _menuAnchor = GlobalKey();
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

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_changed);
    nav.clearSearch = () {
      search.unfocus();
      text.clear();
    };
    _changed();
  }

  List<String>? _importPaths;
  String? _providerId;
  Future<void> _openSettings(
    String? path, {
    List<String>? importPaths,
    String? providerId,
  }) async {
    if (desktopWindow.locked.value || gate) return;
    if (_settingsOpen && path == null) return;
    _importPaths = importPaths;
    _providerId = providerId;
    _settings.value = (
      path: path ?? DesktopSettingsView.appearance,
      sequence: (_settings.value?.sequence ?? 0) + 1,
    );
    if (_settingsOpen) return;
    final previous = FocusManager.instance.primaryFocus;
    setState(() => _settingsOpen = true);
    try {
      await MSheet.show<void>(
        _modals.currentState!.overlay!.context,
        width: 820,
        dialogInsets: const EdgeInsets.fromLTRB(24, 52, 24, 24),
        builder: (context) => SizedBox(
          key: _settingsSheet,
          height: clampDouble(
            MediaQuery.sizeOf(context).height - 104,
            520,
            720,
          ),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  Navigator.of(context).maybePop(),
            },
            child: ValueListenableBuilder(
              valueListenable: _settings,
              builder: (_, request, _) => DesktopSettingsView(
                request: request,
                importPaths: _importPaths,
                providerId: _providerId,
                mediaRoutes: desktopMediaRoutes(inSettings: true),
              ),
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
    });
  }

  @override
  void dispose() {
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
  bool get _insights => home && !nav.results && nav.section == .insights;
  bool get _media => home && !nav.results && nav.section == .media;

  void _sidebar() {
    if (MediaQuery.sizeOf(context).width < sidebarBreakpoint) {
      nav.showDrawer(nav.drawer == .sidebar ? null : .sidebar);
    } else {
      nav.toggleSidebar();
    }
  }

  void _metadata() {
    if (_graph) return nav.toggleGraphDetails();
    if (_insights) return nav.toggleInsightDetails();
    if (_media) {
      if (nav.mediaDetailsAvailable) {
        const key = MoodiaryKVs.desktopMediaDetails;
        key.set(!key.get()!);
      }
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
    key.set(!key.get()!);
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
    // The sidebar is followed by its own divider; the region covers both so
    // the two vertical lines meet in the same pixel column.
    final regionWidth =
        (rail ? MNavRail.width : MSidebar.width) + MDivider.strokeOf(context);
    final windows = theme.platform == TargetPlatform.windows;
    return MWindowBarLeadingRegion(
      width: regionWidth,
      color: colors.fillSubtle,
      showDivider: true,
      child: !windows
          ? null
          : rail
          ? Center(child: DesktopMenuButton(key: _menuAnchor))
          : Padding(
              padding: const EdgeInsetsDirectional.only(start: 12),
              child: Row(
                spacing: 8,
                children: [
                  DesktopMenuButton(key: _menuAnchor),
                  Flexible(
                    child: Text(
                      context.l10n.common.appName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typography.bodySmall.textMuted,
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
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
    final searchShortcut = MKeys.label(
      MKeys.primary(LogicalKeyboardKey.keyK, platform: platform),
      platform: platform,
    );
    return ExitInputGuard(
      barrier: desktopWindow.exitBarrier,
      child: IdleLock(
        timeout: enabled && !gate ? Duration(minutes: minutes) : null,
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
                    _insights ||
                    (_media && nav.mediaDetailsAvailable) ||
                    (_diaries && !hideSearchAndDetails);
                final detailsActive = _graph
                    ? nav.graphDetails
                    : _insights
                    ? nav.insightDetails
                    : _media
                    ? mediaDetails
                    : (overlay ? nav.drawer == .details : metadataVisible) &&
                          nav.hasSelectedDiary &&
                          _diaries;
                final frame = WindowFrame(
                  showDivider: active,
                  leadingRegion: _leadingRegion(
                    context,
                    showSidebar: active && home,
                  ),
                  leadingAction: active && home && narrow
                      ? MIconButton(
                          icon: const Icon(LucideIcons.panelLeft),
                          tooltip: t.desktop.sidebar,
                          tone: nav.drawer == .sidebar ? .selected : .plain,
                          shortcut: MKeys.primary(
                            LogicalKeyboardKey.keyB,
                            shift: true,
                            platform: platform,
                          ),
                          onPressed: _sidebar,
                        )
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
                          DesktopSyncStatusButton(onSettings: _openSettings),
                          if (showDetailsToggle)
                            MIconButton(
                              icon: const Icon(LucideIcons.panelRight),
                              tone: detailsActive ? .selected : .plain,
                              foregroundColor: colors.text,
                              tooltip: t.desktop.detailsPane,
                              shortcut: MKeys.primary(
                                LogicalKeyboardKey.keyI,
                                shift: true,
                                platform: platform,
                              ),
                              onPressed: _metadata,
                            ),
                          MIconButton(
                            icon: const Icon(LucideIcons.plus),
                            foregroundColor: colors.text,
                            tooltip: t.app.homePageAddDiaryButton,
                            shortcut: MKeys.primary(
                              LogicalKeyboardKey.keyN,
                              platform: platform,
                            ),
                            onPressed: _new,
                          ),
                        ],
                  child: ImageDropRegion(
                    accepts: (_) => active && home && !_settingsOpen,
                    preview: importDropPreview,
                    onFiles: (paths) {
                      if (!DropKind.canImport(paths)) {
                        toast.info(
                          message: DropKind.editorFiles(paths)
                              ? t.desktop.dropToEditor
                              : t.desktop.dropHint,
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
                            importPaths: paths,
                          ),
                        );
                      }
                    },
                    child: widget.child,
                  ),
                );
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
                      _syncNow(anchor, ref);
                  }
                }

                final window = CallbackShortcuts(
                  key: _frameKey,
                  bindings: {
                    if (active && !_settingsOpen)
                      _syncShortcut(platform): syncNow,
                  },
                  child: frame,
                );
                final diaries =
                    home &&
                    !nav.graphVisible &&
                    !nav.results &&
                    nav.section == .diaries;
                final editor = diaries && nav.hasSelectedDiary;
                return DesktopCommands(
                  enabled: active,
                  settingsOpen: _settingsOpen,
                  modalNavigator: _modals,
                  settingsSheet: _settingsSheet,
                  menuAnchor: platform == TargetPlatform.windows
                      ? _menuAnchor
                      : null,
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
                      ? (command) => nav.editorCommand?.call(command)
                      : null,
                  recycle: editor
                      ? () {
                          if (!search.hasFocus) nav.recycleCurrent?.call();
                        }
                      : null,
                  selectEntries: () {
                    if (!diaries ||
                        search.hasFocus ||
                        nav.selectAllEntries == null) {
                      return false;
                    }
                    nav.selectAllEntries!();
                    return true;
                  },
                  calendarToday:
                      home && nav.section == .calendar && !nav.results
                      ? () {
                          if (!search.hasFocus) nav.calendarToday?.call();
                        }
                      : null,
                  create: _new,
                  search: () {
                    if (editor && nav.hasTextSelection?.call() == true) {
                      nav.editorCommand?.call(.search);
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
                  toggleMetadata: _metadata,
                  child: DesktopScope(
                    navigation: nav,
                    // Window-wide dialogs cover the bar and the routed content.
                    child: MToastHost(
                      navigatorKey: _modals,
                      obscured: _lockGateActive,
                      child: Navigator(
                        key: _modals,
                        observers: [_observer],
                        onDidRemovePage: (_) {},
                        pages: [MPage<void>(child: window)],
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
