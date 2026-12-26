import 'dart:io';

import 'package:flutter/foundation.dart' show ValueChanged, VoidCallback;
import 'package:moodiary_logging/moodiary_logging.dart';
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
  na.TrayIcon? _tray;
  na.Image? _icon;
  na.ListenerId? _trayListener;
  na.Menu? _menu;
  final _menuItems = <(na.MenuItem, na.ListenerId)>[];
  ValueChanged<DesktopTrayAction>? _onAction;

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
      _onAction = onAction;
      final icon = _loadIcon();
      if (icon != null) {
        _icon = icon;
        tray.icon = icon;
      }
      tray
        ..setTooltip(tooltip)
        ..setContextMenuTrigger(na.ContextMenuTrigger.rightClicked);
      _trayListener = tray.addListener((event) {
        if (event is na.TrayIconClickedEvent ||
            event is na.TrayIconDoubleClickedEvent) {
          onActivate();
        }
      });
      _applyMenu(tray, entries);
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
    try {
      tray.setTooltip(tooltip);
      _applyMenu(tray, entries);
    } catch (error, stack) {
      logger.e('System tray update failed', error: error, stackTrace: stack);
    }
  }

  void _applyMenu(na.TrayIcon tray, List<DesktopTrayEntry> entries) {
    final menu = na.Menu.create();
    if (menu == null) return;
    final nextItems = <(na.MenuItem, na.ListenerId)>[];
    for (final entry in entries) {
      switch (entry) {
        case DesktopTraySeparator():
          menu.addSeparator();
        case DesktopTrayItem(:final action, :final label, :final enabled):
          final item = na.MenuItem.createWithLabelAndType(
            label,
            na.MenuItemType.normal,
          );
          if (item == null) continue;
          item.isEnabled = enabled;
          final listenerId = item.addListener((event) {
            if (event is na.MenuItemClickedEvent) {
              _onAction?.call(action);
            }
          });
          menu.addItem(item);
          nextItems.add((item, listenerId));
      }
    }
    tray.setContextMenu(menu);
    _disposeMenu();
    _menu = menu;
    _menuItems.addAll(nextItems);
  }

  void _disposeMenu() {
    for (final (item, listenerId) in _menuItems) {
      item.removeListener(listenerId);
      item.dispose();
    }
    _menuItems.clear();
    _menu?.dispose();
    _menu = null;
  }

  @override
  void dispose() {
    final tray = _tray;
    _tray = null;
    if (tray != null) {
      try {
        tray.setVisible(false);
        if (_trayListener case final id?) {
          tray.removeListener(id);
        }
        tray.setContextMenu(null);
      } catch (error, stack) {
        logger.e(
          'System tray teardown failed',
          error: error,
          stackTrace: stack,
        );
      } finally {
        _trayListener = null;
        _disposeMenu();
        tray.dispose();
      }
    } else {
      _trayListener = null;
      _disposeMenu();
    }
    _icon?.dispose();
    _icon = null;
    _onAction = null;
  }
}
