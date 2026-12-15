import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/exit_barrier.dart';
import 'package:moodiary_desktop/app/window/window_bar.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

import 'commands.dart';
import 'idle_lock.dart';
import 'navigation.dart';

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
  late final nav = DesktopNavigation(onOpenSettings: _openSettings);
  final _modals = GlobalKey<NavigatorState>();
  final _observer = MBlockingTaskObserver();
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
    _changed();
  }

  Future<void> _openSettings(String? path) async {
    if (desktopWindow.locked.value || gate) return;
    if (_settingsOpen && path == null) return;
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
        dialogInsets: const EdgeInsets.all(24),
        builder: (context) => SizedBox(
          height: 600,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  Navigator.of(context).maybePop(),
            },
            child: ValueListenableBuilder(
              valueListenable: _settings,
              builder: (_, request, _) => DesktopSettingsView(request: request),
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _settingsOpen = false);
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
    nav.select(.diaries);
    search.requestFocus();
    text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: text.text.length,
    );
  }

  void _metadata() {
    if (nav.diariesEmpty) return;
    _root();
    nav.select(.diaries);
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
          ? const Center(child: MoodiaryLogo(size: 16))
          : Padding(
              padding: const EdgeInsetsDirectional.only(start: 12),
              child: Row(
                spacing: 8,
                children: [
                  const MoodiaryLogo(size: 16),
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
                final hideSearchAndDetails = nav.diariesEmpty;
                final detailsActive =
                    metadataVisible &&
                    nav.hasSelectedDiary &&
                    nav.section == .diaries;
                final frame = WindowFrame(
                  showDivider: active,
                  leadingRegion: _leadingRegion(
                    context,
                    showSidebar: active && home,
                  ),
                  center: !active || hideSearchAndDetails
                      ? null
                      : SizedBox(
                          width: 360,
                          child: ValueListenableBuilder<TextEditingValue>(
                            valueListenable: text,
                            builder: (context, value, _) => MField(
                              minHeight: 28,
                              hintText: t.desktop.searchPlaceholder,
                              focusNode: search,
                              controller: text,
                              leading: const Icon(LucideIcons.search, size: 16),
                              trailing: value.text.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: 10,
                                      ),
                                      child: Text(
                                        searchShortcut,
                                        style: theme
                                            .typography
                                            .bodySmall
                                            .textMuted,
                                      ),
                                    )
                                  : null,
                              showClear: true,
                              onChanged: (v) {
                                _root();
                                nav.search(v);
                              },
                              onSubmitted: nav.search,
                            ),
                          ),
                        ),
                  actions: !active
                      ? const []
                      : [
                          InheritedGoRouter(
                            goRouter: widget.router,
                            child: DesktopSyncStatusButton(
                              onConfigureSync: () =>
                                  _openSettings(BackupSyncRoute.path),
                            ),
                          ),
                          if (!hideSearchAndDetails)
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
                  child: widget.child,
                );
                return DesktopCommands(
                  enabled: active,
                  settingsOpen: _settingsOpen,
                  create: _new,
                  search: _search,
                  navigate: (section) {
                    _root();
                    nav.select(section);
                  },
                  settings: _openSettings,
                  theme: (mode) => ref
                      .read(appSettingsControllerProvider.notifier)
                      .setThemeMode(mode),
                  toggleSidebar: nav.toggleSidebar,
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
                        pages: [MPage<void>(child: frame)],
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

class DesktopSyncStatusButton extends ConsumerWidget {
  const DesktopSyncStatusButton({super.key, this.onConfigureSync});

  final VoidCallback? onConfigureSync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final status = ref.watch(syncControllerProvider);
    final configured = ref.watch(syncBackendReadyProvider).value ?? false;

    final Widget icon;
    final String label;
    final Color foreground;
    if (status.isRunning) {
      icon = const MSpinner(size: MSpinner.xs);
      label = t.desktop.syncing;
      foreground = colors.textMuted;
    } else if (!configured) {
      icon = Icon(LucideIcons.cloudOff, size: 16, color: colors.textMuted);
      label = t.desktop.syncOff;
      foreground = colors.textMuted;
    } else if (status.health.isBad) {
      icon = Icon(LucideIcons.circleAlert, size: 16, color: colors.danger.text);
      label = t.sync.statusFailed;
      foreground = colors.danger.text;
    } else {
      icon = Icon(LucideIcons.cloudCheck, size: 16, color: colors.textMuted);
      label = t.sync.statusSynced;
      foreground = colors.textMuted;
    }

    return MInkWell(
      borderRadius: BorderRadius.circular(
        MuiRadius.forHeight(theme.density.controlMd),
      ),
      backgroundColor: MColors.transparent,
      hoverColor: colors.fill,
      pressedColor: colors.fillHover,
      onTap: () {
        if (configured) {
          const SyncLogRoute().push(context);
        } else {
          onConfigureSync?.call();
        }
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: theme.density.controlMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              icon,
              Text(
                label,
                style: theme.typography.bodySmall.withColor(foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
