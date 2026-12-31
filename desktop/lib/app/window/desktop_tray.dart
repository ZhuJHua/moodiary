import 'dart:io';

import 'package:moodiary_desktop/app/i18n/localizations.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:mui/mui.dart';
import 'package:nativeapi/nativeapi.dart' as na;
import 'package:path/path.dart' as p;

typedef DesktopTrayState = ({
  bool interactive,
  bool appLockEnabled,
  bool syncReady,
  bool syncRunning,
  Translations l10n,
  DesktopTranslations desktopL10n,
});

class DesktopTrayController {
  DesktopTrayController({
    required this._showWindow,
    required this._newDiary,
    required this._syncNow,
    required this._lockApp,
    required this._openSettings,
    required this._requestExit,
  });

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
  bool get isMounted => _mounted != null;

  /// Shows the tray icon for [state], or removes it when null.
  void sync(DesktopTrayState? state) {
    if (_disposed || state == _mounted) return;
    if (state == null) {
      _disposeNative();
    } else if (_mounted != null) {
      _updateMenu(state);
    } else if (!_mount(state)) {
      return;
    }
    _mounted = state;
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
    final interactive = state.interactive;
    final l10n = state.l10n;
    final desktopL10n = state.desktopL10n;
    final menu = na.Menu.create()!;
    void addItem(String label, VoidCallback onTap, {bool enabled = true}) {
      final item = na.MenuItem.createWithLabelAndType(label, .normal)!
        ..isEnabled = enabled
        ..addListener((event) {
          if (event is na.MenuItemClickedEvent) onTap();
        });
      menu.addItem(item);
    }

    addItem(desktopL10n.trayShowWindow, _showWindow);
    addItem(l10n.app.homePageAddDiaryButton, () {
      _showWindow();
      _newDiary();
    }, enabled: interactive);
    menu.addSeparator();
    if (state.syncReady || state.appLockEnabled) {
      if (state.syncReady) {
        addItem(
          l10n.sync.syncNow,
          _syncNow,
          enabled: interactive && !state.syncRunning,
        );
      }
      if (state.appLockEnabled) {
        addItem(desktopL10n.lockNow, _lockApp, enabled: interactive);
      }
      menu.addSeparator();
    }
    addItem(desktopL10n.settingsMenu, () {
      _showWindow();
      _openSettings();
    }, enabled: interactive);
    menu.addSeparator();
    addItem(desktopL10n.trayQuit, _requestExit);

    // An open menu must close before its native handle goes away.
    _tray!
      ..closeContextMenu()
      ..setTooltip(l10n.common.appName)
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
    _disposed = true;
    _disposeNative();
  }
}
