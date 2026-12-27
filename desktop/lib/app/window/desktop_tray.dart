import 'dart:io';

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
  return [
    DesktopTrayItem(action: .showWindow, label: state.showWindowLabel),
    DesktopTrayItem(
      action: .newDiary,
      label: state.newDiaryLabel,
      enabled: interactive,
    ),
    const DesktopTraySeparator(),
    if (state.syncReady || state.appLockEnabled) ...[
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

  bool _disposed = false;
  // Null while no tray icon is mounted.
  DesktopTrayState? _mounted;

  void sync(DesktopTrayState state) {
    if (_disposed) return;
    if (!state.enabled) {
      if (_mounted != null) {
        _mounted = null;
        if (_isWindowHidden()) _showWindow();
        _backend.dispose();
      }
      return;
    }
    final entries = buildDesktopTrayMenu(state);
    if (_mounted == null) {
      final mounted = _backend.mount(
        tooltip: state.tooltip,
        entries: entries,
        onActivate: _showWindow,
        onAction: _dispatch,
      );
      if (mounted) _mounted = state;
    } else if (state != _mounted) {
      _backend.update(tooltip: state.tooltip, entries: entries);
      _mounted = state;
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
    if (_mounted != null) _backend.dispose();
    _mounted = null;
  }
}

class NativeDesktopTrayBackend implements DesktopTrayBackend {
  na.TrayIcon? _tray;
  na.Menu? _menu;
  na.Image? _icon;
  ValueChanged<DesktopTrayAction>? _onAction;

  @override
  bool mount({
    required String tooltip,
    required List<DesktopTrayEntry> entries,
    required VoidCallback onActivate,
    required ValueChanged<DesktopTrayAction> onAction,
  }) {
    try {
      final tray = _tray = na.TrayIcon.create();
      if (tray == null) return false;
      _onAction = onAction;
      _icon = na.Image.fromFile(
        p.join(
          p.dirname(Platform.resolvedExecutable),
          r'data\flutter_assets\windows\runner\resources\app_icon.ico',
        ),
      );
      tray
        ..icon = _icon
        ..setContextMenuTrigger(na.ContextMenuTrigger.rightClicked)
        ..addListener((event) {
          if (event is na.TrayIconClickedEvent) onActivate();
        });
      update(tooltip: tooltip, entries: entries);
      tray.setVisible(true);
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
    final menu = na.Menu.create()!;
    for (final entry in entries) {
      switch (entry) {
        case DesktopTraySeparator():
          menu.addSeparator();
        case DesktopTrayItem(:final action, :final label, :final enabled):
          final item = na.MenuItem.createWithLabelAndType(label, .normal)!
            ..isEnabled = enabled
            ..addListener((event) {
              if (event is na.MenuItemClickedEvent) _onAction?.call(action);
            });
          menu.addItem(item);
      }
    }
    // An open menu must close before its native handle goes away.
    tray
      ..closeContextMenu()
      ..setTooltip(tooltip)
      ..setContextMenu(menu);
    _menu?.dispose();
    _menu = menu;
  }

  @override
  void dispose() {
    _onAction = null;
    _tray?.closeContextMenu();
    _tray?.dispose();
    _menu?.dispose();
    _icon?.dispose();
    _tray = null;
    _menu = null;
    _icon = null;
  }
}
