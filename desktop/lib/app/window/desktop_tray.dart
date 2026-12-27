import 'dart:io';

import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:mui/mui.dart';
import 'package:nativeapi/nativeapi.dart' as na;
import 'package:path/path.dart' as p;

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

class DesktopTrayController {
  DesktopTrayController({
    required this._isWindowHidden,
    required this._showWindow,
    required this._newDiary,
    required this._syncNow,
    required this._lockApp,
    required this._openSettings,
    required this._requestExit,
  });

  final bool Function() _isWindowHidden;
  final VoidCallback _showWindow;
  final VoidCallback _newDiary;
  final VoidCallback _syncNow;
  final VoidCallback _lockApp;
  final VoidCallback _openSettings;
  final VoidCallback _requestExit;

  na.TrayIcon? _tray;
  na.Menu? _menu;
  na.Image? _icon;
  DesktopTrayState? _mounted;
  bool _disposed = false;

  void sync(DesktopTrayState state) {
    if (_disposed) return;
    if (!state.enabled) {
      if (_mounted != null) {
        _mounted = null;
        if (_isWindowHidden()) _showWindow();
        _disposeNative();
      }
      return;
    }
    if (_mounted == null) {
      if (_mount(state)) _mounted = state;
    } else if (state != _mounted) {
      _updateMenu(state);
      _mounted = state;
    }
  }

  bool _mount(DesktopTrayState state) {
    try {
      final tray = _tray = na.TrayIcon.create();
      if (tray == null) return false;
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
          if (event is na.TrayIconClickedEvent) _showWindow();
        });
      _updateMenu(state);
      tray.setVisible(true);
      return true;
    } catch (error, stack) {
      logger.e('System tray mount failed', error: error, stackTrace: stack);
      _disposeNative();
      return false;
    }
  }

  void _updateMenu(DesktopTrayState state) {
    final tray = _tray;
    if (tray == null) return;
    final interactive = !state.locked && !state.gate;
    final menu = na.Menu.create()!;
    void addItem(String label, VoidCallback onTap, {bool enabled = true}) {
      final item = na.MenuItem.createWithLabelAndType(label, .normal)!
        ..isEnabled = enabled
        ..addListener((event) {
          if (event is na.MenuItemClickedEvent) onTap();
        });
      menu.addItem(item);
    }

    addItem(state.showWindowLabel, _showWindow);
    addItem(state.newDiaryLabel, () {
      _showWindow();
      _newDiary();
    }, enabled: interactive);
    menu.addSeparator();
    if (state.syncReady || state.appLockEnabled) {
      if (state.syncReady) {
        addItem(
          state.syncNowLabel,
          _syncNow,
          enabled: interactive && !state.syncRunning,
        );
      }
      if (state.appLockEnabled) {
        addItem(state.lockAppLabel, _lockApp, enabled: interactive);
      }
      menu.addSeparator();
    }
    addItem(state.settingsLabel, () {
      _showWindow();
      _openSettings();
    }, enabled: interactive);
    menu.addSeparator();
    addItem(state.quitLabel, _requestExit);

    // An open menu must close before its native handle goes away.
    tray
      ..closeContextMenu()
      ..setTooltip(state.tooltip)
      ..setContextMenu(menu);
    _menu?.dispose();
    _menu = menu;
  }

  void _disposeNative() {
    _tray?.closeContextMenu();
    _tray?.dispose();
    _menu?.dispose();
    _icon?.dispose();
    _tray = null;
    _menu = null;
    _icon = null;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_mounted != null) _disposeNative();
    _mounted = null;
  }
}
