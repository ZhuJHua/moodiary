import 'dart:async' show unawaited;
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/tray_menu.g.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:mui/mui.dart';
import 'package:nativeapi/nativeapi.dart' as na;
import 'package:path/path.dart' as p;

enum DesktopTrayAction {
  showWindow,
  newDiary,
  syncNow,
  lockApp,
  settings,
  quit,
}

sealed class DesktopTrayEntry {
  const DesktopTrayEntry();
}

final class DesktopTrayItem extends DesktopTrayEntry {
  const DesktopTrayItem({
    required this.action,
    required this.label,
    this.enabled = true,
  });

  final DesktopTrayAction action;
  final String label;
  final bool enabled;

  @override
  bool operator ==(Object other) =>
      other is DesktopTrayItem &&
      other.action == action &&
      other.label == label &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(action, label, enabled);
}

final class DesktopTraySeparator extends DesktopTrayEntry {
  const DesktopTraySeparator();
}

typedef DesktopTrayState = ({
  bool enabled,
  bool locked,
  bool gate,
  bool appLockEnabled,
  bool syncReady,
  bool syncRunning,
  String tooltip,
  String showWindowLabel,
  String newDiaryLabel,
  String syncNowLabel,
  String lockAppLabel,
  String settingsLabel,
  String quitLabel,
});

List<DesktopTrayEntry> buildDesktopTrayMenu(DesktopTrayState state) {
  final interactive = !state.locked && !state.gate;
  final hasMiddleSection = state.syncReady || state.appLockEnabled;
  return [
    DesktopTrayItem(action: .showWindow, label: state.showWindowLabel),
    DesktopTrayItem(
      action: .newDiary,
      label: state.newDiaryLabel,
      enabled: interactive,
    ),
    const DesktopTraySeparator(),
    if (hasMiddleSection) ...[
      if (state.syncReady)
        DesktopTrayItem(
          action: .syncNow,
          label: state.syncNowLabel,
          enabled: interactive && !state.syncRunning,
        ),
      if (state.appLockEnabled)
        DesktopTrayItem(
          action: .lockApp,
          label: state.lockAppLabel,
          enabled: interactive,
        ),
      const DesktopTraySeparator(),
    ],
    DesktopTrayItem(
      action: .settings,
      label: state.settingsLabel,
      enabled: interactive,
    ),
    const DesktopTraySeparator(),
    DesktopTrayItem(action: .quit, label: state.quitLabel),
  ];
}

String trayMenuIconName(DesktopTrayAction action) => switch (action) {
  .showWindow => 'show',
  .newDiary => 'newDiary',
  .syncNow => 'sync',
  .lockApp => 'lock',
  .settings => 'settings',
  .quit => 'quit',
};

List<TrayMenuItemData> buildTrayMenuItems(List<DesktopTrayEntry> entries) => [
  for (final entry in entries)
    switch (entry) {
      DesktopTraySeparator() => TrayMenuItemData(
        id: -1,
        isSeparator: true,
        label: '',
        icon: '',
        enabled: false,
        hoverDestructive: false,
      ),
      DesktopTrayItem(:final action, :final label, :final enabled) =>
        TrayMenuItemData(
          id: action.index,
          isSeparator: false,
          label: label,
          icon: trayMenuIconName(action),
          enabled: enabled,
          hoverDestructive: action == .quit,
        ),
    },
];

TrayMenuPalette defaultTrayMenuPalette() =>
    desktopWindow.trayPalette.value ??
    trayMenuPaletteFromTheme(
      buildMuiTheme(brightness: PlatformDispatcher.instance.platformBrightness),
    );

class DesktopTrayMenuPresenter {
  DesktopTrayMenuPresenter({
    TrayMenuHost? host,
    TrayMenuPalette Function()? resolvePalette,
  }) : _host = host ?? TrayMenuHost(),
       _resolvePalette = resolvePalette ?? defaultTrayMenuPalette;

  final TrayMenuHost _host;
  final TrayMenuPalette Function() _resolvePalette;
  int _generation = 0;

  Future<DesktopTrayAction?> show(List<DesktopTrayEntry> entries) async {
    final items = buildTrayMenuItems(entries);
    if (items.isEmpty) return null;
    final generation = ++_generation;
    final selectedId = await _host.show(items, _resolvePalette());
    if (generation != _generation || selectedId == null) return null;
    if (selectedId < 0 || selectedId >= DesktopTrayAction.values.length) {
      return null;
    }
    final action = DesktopTrayAction.values[selectedId];
    final enabled = entries.whereType<DesktopTrayItem>().any(
      (item) => item.action == action && item.enabled,
    );
    return enabled ? action : null;
  }

  Future<void> hide() async {
    _generation++;
    await _host.hide();
  }
}

abstract interface class DesktopTrayBackend {
  bool mount({
    required String tooltip,
    required List<DesktopTrayEntry> entries,
    required VoidCallback onActivate,
    required ValueChanged<DesktopTrayAction> onAction,
  });

  void update({
    required String tooltip,
    required List<DesktopTrayEntry> entries,
  });

  void dispose();
}

class DesktopTrayController {
  DesktopTrayController({
    required this._backend,
    required this._isWindowHidden,
    required this._showWindow,
    required this._newDiary,
    required this._syncNow,
    required this._lockApp,
    required this._openSettings,
    required this._requestExit,
  });

  final DesktopTrayBackend _backend;
  final bool Function() _isWindowHidden;
  final VoidCallback _showWindow;
  final VoidCallback _newDiary;
  final VoidCallback _syncNow;
  final VoidCallback _lockApp;
  final VoidCallback _openSettings;
  final VoidCallback _requestExit;

  bool _active = false;
  bool _disposed = false;
  DesktopTrayState? _lastState;

  bool get isActive => _active;

  void sync(DesktopTrayState state) {
    if (_disposed) return;
    if (!state.enabled) {
      if (_active) {
        _active = false;
        _lastState = null;
        if (_isWindowHidden()) _showWindow();
        _backend.dispose();
      }
      return;
    }

    final entries = buildDesktopTrayMenu(state);
    if (!_active) {
      _active = _backend.mount(
        tooltip: state.tooltip,
        entries: entries,
        onActivate: _showWindow,
        onAction: _dispatch,
      );
      if (_active) _lastState = state;
      return;
    }
    if (state != _lastState) {
      _backend.update(tooltip: state.tooltip, entries: entries);
      _lastState = state;
    }
  }

  void _dispatch(DesktopTrayAction action) {
    switch (action) {
      case .showWindow:
        _showWindow();
      case .newDiary:
        _showWindow();
        _newDiary();
      case .syncNow:
        _syncNow();
      case .lockApp:
        _lockApp();
      case .settings:
        _showWindow();
        _openSettings();
      case .quit:
        _requestExit();
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _lastState = null;
    if (_active) {
      _active = false;
      _backend.dispose();
    }
  }
}

class NativeDesktopTrayBackend implements DesktopTrayBackend {
  NativeDesktopTrayBackend({DesktopTrayMenuPresenter? presenter})
    : _presenter = presenter ?? DesktopTrayMenuPresenter();

  final DesktopTrayMenuPresenter _presenter;
  na.TrayIcon? _tray;
  na.Image? _icon;
  na.ListenerId? _trayListener;
  List<DesktopTrayEntry> _entries = const [];
  ValueChanged<DesktopTrayAction>? _onAction;
  bool _mounted = false;

  na.Image? _loadIcon() {
    final exeDir = p.dirname(Platform.resolvedExecutable);
    final iconPath = p.join(
      exeDir,
      'data',
      'flutter_assets',
      'windows',
      'runner',
      'resources',
      'app_icon.ico',
    );
    if (!File(iconPath).existsSync()) return null;
    return na.Image.fromFile(iconPath);
  }

  @override
  bool mount({
    required String tooltip,
    required List<DesktopTrayEntry> entries,
    required VoidCallback onActivate,
    required ValueChanged<DesktopTrayAction> onAction,
  }) {
    try {
      final tray = na.TrayIcon.create();
      if (tray == null) return false;
      _mounted = true;
      _onAction = onAction;
      _entries = List.unmodifiable(entries);
      final icon = _loadIcon();
      if (icon != null) {
        _icon = icon;
        tray.icon = icon;
      }
      tray
        ..setTooltip(tooltip)
        ..setContextMenuTrigger(na.ContextMenuTrigger.none);
      _trayListener = tray.addListener((event) {
        if (event is na.TrayIconClickedEvent ||
            event is na.TrayIconDoubleClickedEvent) {
          unawaited(_hideMenu());
          onActivate();
        } else if (event is na.TrayIconRightClickedEvent) {
          unawaited(_presentMenu());
        }
      });
      tray.setVisible(true);
      _tray = tray;
      return true;
    } catch (error, stack) {
      logger.e('System tray mount failed', error: error, stackTrace: stack);
      dispose();
      return false;
    }
  }

  @override
  void update({
    required String tooltip,
    required List<DesktopTrayEntry> entries,
  }) {
    final tray = _tray;
    if (tray == null) return;
    _entries = List.unmodifiable(entries);
    try {
      tray.setTooltip(tooltip);
    } catch (error, stack) {
      logger.e('System tray update failed', error: error, stackTrace: stack);
    }
  }

  Future<void> _presentMenu() async {
    try {
      final action = await _presenter.show(_entries);
      if (!_mounted || action == null) return;
      _onAction?.call(action);
    } catch (error, stack) {
      logger.e(
        'System tray context menu failed',
        error: error,
        stackTrace: stack,
      );
    }
  }

  Future<void> _hideMenu() async {
    try {
      await _presenter.hide();
    } catch (error, stack) {
      logger.e(
        'System tray context menu hide failed',
        error: error,
        stackTrace: stack,
      );
    }
  }

  @override
  void dispose() {
    _mounted = false;
    unawaited(_hideMenu());
    final tray = _tray;
    _tray = null;
    if (tray != null) {
      try {
        tray.setVisible(false);
        if (_trayListener case final id?) {
          tray.removeListener(id);
        }
      } catch (error, stack) {
        logger.e(
          'System tray teardown failed',
          error: error,
          stackTrace: stack,
        );
      } finally {
        _trayListener = null;
        tray.dispose();
      }
    } else {
      _trayListener = null;
    }
    _icon?.dispose();
    _icon = null;
    _entries = const [];
    _onAction = null;
  }
}
