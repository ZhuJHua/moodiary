import 'dart:async';
import 'dart:ffi' show Pointer, Void;
import 'dart:io' show Platform;
import 'dart:ui' show AppExitResponse;

import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart' show ServicesBinding;
import 'package:moodiary_desktop/app/window/exit_barrier.dart';
import 'package:moodiary_desktop/app/window/tray_menu.g.dart';
import 'package:moodiary_desktop/app/window/window_bounds.dart';
import 'package:moodiary_desktop/app/window/window_events.g.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';
import 'package:window_manager/window_manager.dart';

final desktopWindow = DesktopWindow();

Future<void> presentDesktopWindow({
  required WidgetsBinding binding,
  required FutureOr<void> Function() restoreBounds,
  required VoidCallback show,
}) async {
  // Leave the build stack even when startup was already settled at mount.
  await Future<void>.delayed(Duration.zero);
  try {
    try {
      await restoreBounds();
    } catch (error, stack) {
      logger.e('Window bounds restore failed', error: error, stackTrace: stack);
    }
    // Let native size notifications reach the view before sending any scene.
    await Future<void>.delayed(Duration.zero);
    binding.allowFirstFrame();
    binding.scheduleForcedFrame();
    await binding.waitUntilFirstFrameRasterized.timeout(
      const Duration(seconds: 2),
      onTimeout: () {},
    );
  } finally {
    show();
  }
}

enum DesktopCloseBehavior {
  quit('quit'),
  tray('tray');

  const DesktopCloseBehavior(this.value);
  final String value;

  static DesktopCloseBehavior fromValue(String? raw) =>
      raw == tray.value ? tray : quit;
}

TrayMenuPalette trayMenuPaletteFromTheme(MuiThemeData theme) {
  final colors = theme.colors;
  return TrayMenuPalette(
    raised: colors.raised.toARGB32(),
    border: colors.border.toARGB32(),
    divider: colors.divider.toARGB32(),
    fillHover: colors.fillHover.toARGB32(),
    fillPressed: colors.fillPressed.toARGB32(),
    text: colors.text.toARGB32(),
    textMuted: colors.textMuted.toARGB32(),
    disabledText: theme.disabledForeground.toARGB32(),
    dangerSubtle: colors.danger.subtle.toARGB32(),
    dangerSubtlePressed: colors.danger.subtlePressed.toARGB32(),
    dangerText: colors.danger.text.toARGB32(),
    dark: theme.isDark,
  );
}

class DesktopWindow implements WindowEvents {
  DesktopWindow({this._hide, this._quit, bool Function()? hideOnClose})
    : _hideOnClose = hideOnClose ?? _defaultHideOnClose;

  static bool _defaultHideOnClose() =>
      Platform.isMacOS ||
      (Platform.isWindows &&
          KVStore.isInstalled &&
          DesktopCloseBehavior.fromValue(
                MoodiaryKVs.desktopCloseBehavior.get(),
              ) ==
              .tray);

  final VoidCallback? _hide;
  final VoidCallback? _quit;
  final bool Function() _hideOnClose;
  Window? _window;

  Window? get nativeWindow => _window;
  bool get isVisible => _window?.isVisible ?? true;

  final isFullScreen = ValueNotifier(false);
  bool get fullScreen => _window?.isFullScreen ?? isFullScreen.value;

  void _runInIdlePhase(VoidCallback action) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      action();
    } else {
      Timer.run(action);
    }
  }

  void setFullScreen(bool value) => _runInIdlePhase(() {
    final main = _window;
    if (main == null) {
      isFullScreen.value = value;
      return;
    }
    main.isFullScreen = value;
    isFullScreen.value = main.isFullScreen;
  });

  void toggleFullScreen() => setFullScreen(!fullScreen);
  final maximized = ValueNotifier(false);
  final locked = ValueNotifier(false);
  TrayMenuPalette? _trayPalette;
  TrayMenuPalette? get trayPalette => _trayPalette;
  bool? _lastDark;
  Color? _lastBackground;
  bool canDeliver() => !locked.value;
  final lockFromSleep = ValueNotifier(false);
  Future<bool> Function()? onFlush;
  Future<void> Function()? onShutdown;
  final _shutdownHooks = <FutureOr<void> Function()>[];
  Future<void>? _shutdown;
  Future<void> _runShutdown() => _shutdown ??= _shutdownOnce();

  VoidCallback addShutdownHook(FutureOr<void> Function() hook) {
    _shutdownHooks.add(hook);
    return () => _shutdownHooks.remove(hook);
  }

  Future<void> _shutdownOnce() async {
    for (final hook in _shutdownHooks.toList()) {
      try {
        await Future<void>.sync(hook);
      } catch (e, s) {
        logger.e('Desktop shutdown hook failed', error: e, stackTrace: s);
      }
    }
    try {
      await onShutdown?.call().timeout(const Duration(seconds: 6));
    } catch (e, s) {
      logger.e('Desktop shutdown failed', error: e, stackTrace: s);
    }
  }

  late final exitBarrier = ExitBarrier(
    flush: () {
      _persistWindow();
      return onFlush?.call() ?? Future.value(true);
    },
    reveal: show,
  );

  bool _quitting = false;
  bool _presented = false;
  bool get isPresented => _presented;
  bool _maximizeOnShow = false;
  Timer? _saveTimer;
  Rect? _normalBounds;

  Future<void> configure(MuiThemeData theme) async {
    WindowEvents.setUp(this);
    // A hidden host may have no active window during startup.
    final handle = await WindowHost().handle();
    final window = Window.createWithNativeWindow(
      Pointer<Void>.fromAddress(handle),
    )!;
    _window = window;
    window
      ..title = 'Moodiary'
      ..titleBarStyle = TitleBarStyle.hidden;
    if (Platform.isMacOS) {
      window.isWindowControlButtonsVisible = true;
    }
    window.addListener(_onWindowEvent);
    maximized.value = window.isMaximized;
    isFullScreen.value = window.isFullScreen;
    syncWindowAppearance(theme);
    AppLifecycleListener(
      onExitRequested: () async {
        try {
          return await handleTerminateRequest();
        } finally {
          await WindowHost().exitAnswered();
        }
      },
    );
  }

  void _onWindowEvent(WindowEvent event) {
    switch (event) {
      case WindowCloseRequestedEvent(:final request):
        // Required session-end notifications use the runner’s bounded flush.
        if (!_quitting && request.isCancelable) {
          request.cancel();
          unawaited(handleMainCloseRequest());
        }
      case WindowEnteredFullScreenEvent():
        isFullScreen.value = true;
      case WindowExitedFullScreenEvent():
        isFullScreen.value = false;
        maximized.value = _window?.isMaximized ?? false;
        _scheduleSaveBounds();
      case WindowMaximizedEvent():
        maximized.value = true;
        _scheduleSaveBounds();
      case WindowRestoredEvent():
        maximized.value = _window?.isMaximized ?? false;
        _scheduleSaveBounds();
      case WindowMovedEvent() || WindowResizedEvent():
        _scheduleSaveBounds();
      default:
        break;
    }
  }

  Future<void> restoreBounds() async {
    final main = _window!;
    final areas = (await WindowHost().workAreas())
        .map(
          (area) => Rect.fromLTWH(area.left, area.top, area.width, area.height),
        )
        .where((area) => !area.isEmpty && area.isFinite)
        .toList();
    Rect? saved;
    if (KVStore.isInstalled) {
      saved = switch ((
        MoodiaryKVs.windowLeft.get(),
        MoodiaryKVs.windowTop.get(),
        MoodiaryKVs.windowWidth.get(),
        MoodiaryKVs.windowHeight.get(),
      )) {
        (final x?, final y?, final w?, final h?) => Rect.fromLTWH(x, y, w, h),
        _ => null,
      };
      _maximizeOnShow = MoodiaryKVs.windowMaximized.get()!;
    }
    final bounds = fitWindowBounds(saved, areas);
    main.minimumSize = effectiveMinimum(bounds.size).toNative();
    main.bounds = bounds.toNative();
    _normalBounds = bounds;
  }

  void completeStartupShow() {
    _presented = true;
    if (_maximizeOnShow) _window!.maximize();
    unawaited(show());
    _captureBounds();
  }

  Future<void> show() async {
    final main = _window;
    if (main == null) return;
    if (main.isMinimized) main.restore();
    if (!main.isVisible) main.show();
    main.focus();
  }

  void startDragging() => _window?.startDragging();
  void minimize() => _window?.minimize();
  Future<void> requestExit() async {
    await ServicesBinding.instance.exitApplication(.cancelable);
  }

  void requestClose() => _window?.close();

  void toggleZoom() => _runInIdlePhase(() {
    final main = _window;
    if (main == null) return;
    if (main.isMaximized) {
      main.unmaximize();
    } else {
      _captureBounds();
      main.maximize();
    }
    maximized.value = main.isMaximized;
  });

  void syncWindowAppearance(MuiThemeData theme) {
    _trayPalette = trayMenuPaletteFromTheme(theme);
    final window = _window;
    if (window == null) return;
    if (_lastDark != theme.isDark) {
      _lastDark = theme.isDark;
      unawaited(WindowHost().setAppearance(theme.isDark));
    }
    final background = theme.colors.background;
    if (_lastBackground != background) {
      _lastBackground = background;
      window.backgroundColor = background.toNative();
    }
  }

  void setLocked(bool value, {bool fromSleep = false}) {
    lockFromSleep.value = value && fromSleep;
    if (value) endFileDrag();
    locked.value = value;
    final main = _window;
    if (value &&
        _presented &&
        main != null &&
        (!main.isVisible || main.isMinimized)) {
      unawaited(show());
    }
  }

  Future<AppExitResponse> handleTerminateRequest() async {
    if (_quitting) {
      await _runShutdown();
      return .exit;
    }
    if (await exitBarrier.request() == ExitDecision.cancel) return .cancel;
    _quitting = true;
    await _runShutdown();
    return .exit;
  }

  Future<void> handleMainCloseRequest() async {
    if (_quitting) return;
    final hideOnly = _hideOnClose();
    final decision = await exitBarrier.request(hideOnly: hideOnly);
    if (decision == ExitDecision.cancel || _quitting) return;
    if (hideOnly && decision == ExitDecision.saved) {
      (_hide ?? _window!.hide)();
      exitBarrier.blocked.value = false;
      return;
    }
    _quitting = true;
    await _runShutdown();
    if (_quit case final quit?) {
      quit();
    } else {
      await ServicesBinding.instance.exitApplication(.required);
    }
  }

  @override
  void sleep() {
    if (!AppLockPin.enabled.value) return;
    if (KVStore.isInstalled &&
        !(MoodiaryKVs.desktopLockOnSleep.get() ?? true)) {
      return;
    }
    setLocked(true, fromSleep: true);
  }

  @override
  Future<void> sessionEnding() async {
    await Future.wait([exitBarrier.flushForSessionEnd(), _runShutdown()]);
  }

  @override
  void dragEntered(double x, double y, List<String> paths) {
    endFileDrag();
    dragUpdated(x, y, paths);
  }

  @override
  void dragUpdated(double x, double y, List<String> paths) {
    if (locked.value || exitBarrier.blocked.value) return endFileDrag();
    updateFileDrag(Offset(x, y), paths);
  }

  @override
  void dragExited() => endFileDrag();

  @override
  void filesDropped(double x, double y, List<String> paths) {
    if (locked.value || exitBarrier.blocked.value) return endFileDrag();
    dispatchFileDrop(Offset(x, y), paths);
  }

  void _scheduleSaveBounds() {
    if (!_presented) return;
    _captureBounds();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 200), _saveBounds);
  }

  void _captureBounds() {
    final main = _window;
    if (main == null || main.isMinimized || main.isFullScreen) return;
    maximized.value = main.isMaximized;
    if (maximized.value || _normalBounds == null) return;
    final rect = main.bounds.toRect();
    if (!rect.isEmpty && rect.isFinite) _normalBounds = rect;
  }

  void _saveBounds() {
    final rect = _normalBounds;
    if (rect == null || !KVStore.isInstalled) return;
    MoodiaryKVs.windowMaximized.set(maximized.value);
    MoodiaryKVs.windowLeft.set(rect.left);
    MoodiaryKVs.windowTop.set(rect.top);
    MoodiaryKVs.windowWidth.set(rect.width);
    MoodiaryKVs.windowHeight.set(rect.height);
  }

  void _persistWindow() {
    _saveTimer?.cancel();
    try {
      _captureBounds();
      _saveBounds();
    } catch (error, stack) {
      logger.e('Window state save failed', error: error, stackTrace: stack);
    }
  }
}
