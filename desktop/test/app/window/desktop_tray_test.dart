import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/desktop_tray.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/tray_menu.g.dart';
import 'package:mui/mui.dart';

class _FakeTrayBackend implements DesktopTrayBackend {
  int mounts = 0;
  int updates = 0;
  int disposes = 0;
  bool mounted = false;
  String? tooltip;
  List<DesktopTrayEntry> entries = const [];
  VoidCallback? onActivate;
  ValueChanged<DesktopTrayAction>? onAction;
  final List<String> log;

  _FakeTrayBackend([List<String>? log]) : log = log ?? [];

  @override
  bool mount({
    required String tooltip,
    required List<DesktopTrayEntry> entries,
    required VoidCallback onActivate,
    required ValueChanged<DesktopTrayAction> onAction,
  }) {
    mounts++;
    mounted = true;
    this.tooltip = tooltip;
    this.entries = entries;
    this.onActivate = onActivate;
    this.onAction = onAction;
    log.add('mount');
    return true;
  }

  @override
  void update({
    required String tooltip,
    required List<DesktopTrayEntry> entries,
  }) {
    updates++;
    this.tooltip = tooltip;
    this.entries = entries;
    log.add('update');
  }

  @override
  void dispose() {
    disposes++;
    mounted = false;
    onActivate = null;
    onAction = null;
    log.add('dispose');
  }
}

class _FakeTrayMenuHost extends TrayMenuHost {
  final List<({List<TrayMenuItemData> items, TrayMenuPalette palette})> shows =
      [];
  final List<Completer<int?>> pending = [];
  int hideCalls = 0;

  @override
  Future<int?> show(List<TrayMenuItemData> items, TrayMenuPalette palette) {
    shows.add((items: items, palette: palette));
    final completer = Completer<int?>();
    pending.add(completer);
    return completer.future;
  }

  @override
  Future<void> hide() async {
    hideCalls++;
    for (final completer in pending) {
      if (!completer.isCompleted) completer.complete(null);
    }
  }
}

DesktopTrayState _state({
  bool enabled = true,
  bool locked = false,
  bool gate = false,
  bool appLockEnabled = false,
  bool syncReady = false,
  bool syncRunning = false,
  String tooltip = 'Moodiary',
  String showWindowLabel = 'Show Moodiary',
  String newDiaryLabel = 'New Diary',
  String syncNowLabel = 'Sync Now',
  String lockAppLabel = 'Lock App',
  String settingsLabel = 'Settings…',
  String quitLabel = 'Quit Moodiary',
}) => (
  enabled: enabled,
  locked: locked,
  gate: gate,
  appLockEnabled: appLockEnabled,
  syncReady: syncReady,
  syncRunning: syncRunning,
  tooltip: tooltip,
  showWindowLabel: showWindowLabel,
  newDiaryLabel: newDiaryLabel,
  syncNowLabel: syncNowLabel,
  lockAppLabel: lockAppLabel,
  settingsLabel: settingsLabel,
  quitLabel: quitLabel,
);

void main() {
  group('buildDesktopTrayMenu', () {
    test('builds full menu when unlocked with sync ready and app lock on', () {
      final menu = buildDesktopTrayMenu(
        _state(syncReady: true, appLockEnabled: true),
      );
      expect(menu, const [
        DesktopTrayItem(action: .showWindow, label: 'Show Moodiary'),
        DesktopTrayItem(action: .newDiary, label: 'New Diary'),
        DesktopTraySeparator(),
        DesktopTrayItem(action: .syncNow, label: 'Sync Now'),
        DesktopTrayItem(action: .lockApp, label: 'Lock App'),
        DesktopTraySeparator(),
        DesktopTrayItem(action: .settings, label: 'Settings…'),
        DesktopTraySeparator(),
        DesktopTrayItem(action: .quit, label: 'Quit Moodiary'),
      ]);
    });

    test('omits sync and lock items without consecutive separators', () {
      final menu = buildDesktopTrayMenu(_state());
      expect(menu, const [
        DesktopTrayItem(action: .showWindow, label: 'Show Moodiary'),
        DesktopTrayItem(action: .newDiary, label: 'New Diary'),
        DesktopTraySeparator(),
        DesktopTrayItem(action: .settings, label: 'Settings…'),
        DesktopTraySeparator(),
        DesktopTrayItem(action: .quit, label: 'Quit Moodiary'),
      ]);
    });

    test('disables sync now while a sync is running', () {
      final menu = buildDesktopTrayMenu(
        _state(syncReady: true, syncRunning: true),
      );
      final sync = menu.whereType<DesktopTrayItem>().singleWhere(
        (item) => item.action == .syncNow,
      );
      expect(sync.enabled, isFalse);
      final newDiary = menu.whereType<DesktopTrayItem>().singleWhere(
        (item) => item.action == .newDiary,
      );
      expect(newDiary.enabled, isTrue);
    });

    test(
      'disables interactive items while locked and keeps show/quit active',
      () {
        final menu = buildDesktopTrayMenu(
          _state(locked: true, syncReady: true, appLockEnabled: true),
        );
        final byAction = {
          for (final item in menu.whereType<DesktopTrayItem>())
            item.action: item.enabled,
        };
        expect(byAction, {
          DesktopTrayAction.showWindow: true,
          DesktopTrayAction.newDiary: false,
          DesktopTrayAction.syncNow: false,
          DesktopTrayAction.lockApp: false,
          DesktopTrayAction.settings: false,
          DesktopTrayAction.quit: true,
        });
      },
    );

    test('disables interactive items while a startup gate is active', () {
      final menu = buildDesktopTrayMenu(
        _state(gate: true, syncReady: true, appLockEnabled: true),
      );
      final byAction = {
        for (final item in menu.whereType<DesktopTrayItem>())
          item.action: item.enabled,
      };
      expect(byAction, {
        DesktopTrayAction.showWindow: true,
        DesktopTrayAction.newDiary: false,
        DesktopTrayAction.syncNow: false,
        DesktopTrayAction.lockApp: false,
        DesktopTrayAction.settings: false,
        DesktopTrayAction.quit: true,
      });
    });
  });

  group('trayMenuPaletteFromTheme & buildTrayMenuItems', () {
    test('extracts exact ARGB tokens for light, dark, and high-contrast', () {
      for (final theme in [
        buildMuiTheme(brightness: Brightness.light),
        buildMuiTheme(brightness: Brightness.dark, accent: MuiAccent.blue),
        buildMuiTheme(
          brightness: Brightness.light,
          accent: MuiAccent.jade,
          contrastLevel: 1,
        ),
        buildMuiTheme(
          brightness: Brightness.dark,
          accent: MuiAccent.crimson,
          contrastLevel: 1,
        ),
      ]) {
        final palette = trayMenuPaletteFromTheme(theme);
        expect(palette.raised, theme.colors.raised.toARGB32());
        expect(palette.border, theme.colors.border.toARGB32());
        expect(palette.divider, theme.colors.divider.toARGB32());
        expect(palette.fillHover, theme.colors.fillHover.toARGB32());
        expect(palette.fillPressed, theme.colors.fillPressed.toARGB32());
        expect(palette.text, theme.colors.text.toARGB32());
        expect(palette.textMuted, theme.colors.textMuted.toARGB32());
        expect(palette.disabledText, theme.disabledForeground.toARGB32());
        expect(palette.dangerSubtle, theme.colors.danger.subtle.toARGB32());
        expect(
          palette.dangerSubtlePressed,
          theme.colors.danger.subtlePressed.toARGB32(),
        );
        expect(palette.dangerText, theme.colors.danger.text.toARGB32());
        expect(palette.dark, theme.isDark);
      }

      final normalLight = trayMenuPaletteFromTheme(
        buildMuiTheme(brightness: Brightness.light),
      );
      final highContrastLight = trayMenuPaletteFromTheme(
        buildMuiTheme(brightness: Brightness.light, contrastLevel: 1),
      );
      expect(highContrastLight, isNot(normalLight));
      expect(highContrastLight.border, isNot(normalLight.border));
      expect(highContrastLight.text, isNot(normalLight.text));
    });

    test('DesktopWindow.syncWindowAppearance updates trayPalette notifier', () {
      final window = DesktopWindow();
      var notifications = 0;
      window.trayPalette.addListener(() => notifications++);

      final light = buildMuiTheme(brightness: Brightness.light);
      final highContrast = buildMuiTheme(
        brightness: Brightness.light,
        contrastLevel: 1,
      );
      final dark = buildMuiTheme(
        brightness: Brightness.dark,
        accent: MuiAccent.blue,
      );

      window.syncWindowAppearance(light);
      expect(window.trayPalette.value, trayMenuPaletteFromTheme(light));
      expect(notifications, 1);

      // Identical palette does not fire redundant notifications.
      window.syncWindowAppearance(light);
      expect(notifications, 1);

      window.syncWindowAppearance(highContrast);
      expect(window.trayPalette.value, trayMenuPaletteFromTheme(highContrast));
      expect(notifications, 2);

      window.syncWindowAppearance(dark);
      expect(window.trayPalette.value, trayMenuPaletteFromTheme(dark));
      expect(notifications, 3);
    });

    test('sets icons, separator flags, and hoverDestructive on quit only', () {
      final entries = buildDesktopTrayMenu(
        _state(syncReady: true, appLockEnabled: true, syncRunning: true),
      );
      final items = buildTrayMenuItems(entries);
      expect(items, [
        TrayMenuItemData(
          id: DesktopTrayAction.showWindow.index,
          isSeparator: false,
          label: 'Show Moodiary',
          icon: 'show',
          enabled: true,
          hoverDestructive: false,
        ),
        TrayMenuItemData(
          id: DesktopTrayAction.newDiary.index,
          isSeparator: false,
          label: 'New Diary',
          icon: 'newDiary',
          enabled: true,
          hoverDestructive: false,
        ),
        TrayMenuItemData(
          id: -1,
          isSeparator: true,
          label: '',
          icon: '',
          enabled: false,
          hoverDestructive: false,
        ),
        TrayMenuItemData(
          id: DesktopTrayAction.syncNow.index,
          isSeparator: false,
          label: 'Sync Now',
          icon: 'sync',
          enabled: false,
          hoverDestructive: false,
        ),
        TrayMenuItemData(
          id: DesktopTrayAction.lockApp.index,
          isSeparator: false,
          label: 'Lock App',
          icon: 'lock',
          enabled: true,
          hoverDestructive: false,
        ),
        TrayMenuItemData(
          id: -1,
          isSeparator: true,
          label: '',
          icon: '',
          enabled: false,
          hoverDestructive: false,
        ),
        TrayMenuItemData(
          id: DesktopTrayAction.settings.index,
          isSeparator: false,
          label: 'Settings…',
          icon: 'settings',
          enabled: true,
          hoverDestructive: false,
        ),
        TrayMenuItemData(
          id: -1,
          isSeparator: true,
          label: '',
          icon: '',
          enabled: false,
          hoverDestructive: false,
        ),
        TrayMenuItemData(
          id: DesktopTrayAction.quit.index,
          isSeparator: false,
          label: 'Quit Moodiary',
          icon: 'quit',
          enabled: true,
          hoverDestructive: true,
        ),
      ]);
      expect(
        items.where((item) => item.hoverDestructive).map((item) => item.id),
        [DesktopTrayAction.quit.index],
      );
    });
  });

  group('DesktopTrayMenuPresenter', () {
    test('dispatches selected action and returns null on dismissal', () async {
      final host = _FakeTrayMenuHost();
      var currentTheme = buildMuiTheme(brightness: Brightness.light);
      final presenter = DesktopTrayMenuPresenter(
        host: host,
        resolvePalette: () => trayMenuPaletteFromTheme(currentTheme),
      );
      final entries = buildDesktopTrayMenu(
        _state(syncReady: true, appLockEnabled: true),
      );

      final first = presenter.show(entries);
      expect(host.shows, hasLength(1));
      expect(host.shows.last.palette, trayMenuPaletteFromTheme(currentTheme));
      host.pending.last.complete(DesktopTrayAction.settings.index);
      expect(await first, DesktopTrayAction.settings);

      currentTheme = buildMuiTheme(brightness: Brightness.dark);
      final second = presenter.show(entries);
      expect(host.shows, hasLength(2));
      expect(host.shows.last.palette, trayMenuPaletteFromTheme(currentTheme));
      host.pending.last.complete(null);
      expect(await second, isNull);
    });

    test('ignores disabled item selections and invalid ids', () async {
      final host = _FakeTrayMenuHost();
      final presenter = DesktopTrayMenuPresenter(
        host: host,
        resolvePalette: () => trayMenuPaletteFromTheme(
          buildMuiTheme(brightness: Brightness.light),
        ),
      );
      final entries = buildDesktopTrayMenu(
        _state(locked: true, syncReady: true, appLockEnabled: true),
      );

      final disabledPick = presenter.show(entries);
      host.pending.last.complete(DesktopTrayAction.settings.index);
      expect(await disabledPick, isNull);

      final outOfRangePick = presenter.show(entries);
      host.pending.last.complete(999);
      expect(await outOfRangePick, isNull);

      final quitPick = presenter.show(entries);
      host.pending.last.complete(DesktopTrayAction.quit.index);
      expect(await quitPick, DesktopTrayAction.quit);
    });

    test(
      'supersedes prior pending menu on re-entrant show and on hide',
      () async {
        final host = _FakeTrayMenuHost();
        final presenter = DesktopTrayMenuPresenter(
          host: host,
          resolvePalette: () => trayMenuPaletteFromTheme(
            buildMuiTheme(brightness: Brightness.light),
          ),
        );
        final entries = buildDesktopTrayMenu(_state());

        final first = presenter.show(entries);
        final second = presenter.show(entries);
        host.pending[0].complete(DesktopTrayAction.showWindow.index);
        host.pending[1].complete(DesktopTrayAction.newDiary.index);
        expect(await first, isNull);
        expect(await second, DesktopTrayAction.newDiary);

        final third = presenter.show(entries);
        await presenter.hide();
        expect(host.hideCalls, 1);
        expect(await third, isNull);
      },
    );
  });

  group('DesktopTrayController Mode 1 lifecycle', () {
    test(
      'stays unmounted in quit mode and mounts only when tray mode is on',
      () {
        final events = <String>[];
        final backend = _FakeTrayBackend(events);
        final controller = DesktopTrayController(
          backend: backend,
          isWindowHidden: () => false,
          showWindow: () => events.add('show'),
          newDiary: () => events.add('new'),
          syncNow: () => events.add('sync'),
          lockApp: () => events.add('lock'),
          openSettings: () => events.add('settings'),
          requestExit: () => events.add('exit'),
        );

        controller.sync(_state(enabled: false));
        expect(controller.isActive, isFalse);
        expect(backend.mounts, 0);

        final initial = _state(syncReady: true, appLockEnabled: true);
        controller.sync(initial);
        expect(controller.isActive, isTrue);
        expect(backend.mounts, 1);
        expect(backend.updates, 0);

        // Identical state does not rebuild the native menu.
        controller.sync(initial);
        expect(backend.updates, 0);

        // Locale / state transitions rebuild the menu and tooltip.
        controller.sync(
          _state(
            locked: true,
            syncReady: true,
            appLockEnabled: true,
            tooltip: '心晴日记',
            showWindowLabel: '显示心晴日记',
            quitLabel: '退出心晴日记',
          ),
        );
        expect(backend.updates, 1);
        expect(backend.tooltip, '心晴日记');
        expect(
          backend.entries.whereType<DesktopTrayItem>().first.label,
          '显示心晴日记',
        );

        controller.dispose();
        expect(controller.isActive, isFalse);
        expect(backend.disposes, 1);

        // Subsequent syncs after shutdown disposal are ignored.
        controller.sync(_state());
        expect(backend.mounts, 1);
      },
    );

    test(
      'reveals hidden window before disposing tray when switching to quit',
      () {
        final events = <String>[];
        final backend = _FakeTrayBackend(events);
        var hidden = true;
        final controller = DesktopTrayController(
          backend: backend,
          isWindowHidden: () => hidden,
          showWindow: () {
            hidden = false;
            events.add('show');
          },
          newDiary: () {},
          syncNow: () {},
          lockApp: () {},
          openSettings: () {},
          requestExit: () {},
        );

        controller.sync(_state());
        expect(controller.isActive, isTrue);

        controller.sync(_state(enabled: false));
        expect(controller.isActive, isFalse);
        expect(hidden, isFalse);
        expect(events, ['mount', 'show', 'dispose']);

        // Switching off when already visible does not call show again.
        controller.sync(_state());
        events.clear();
        controller.sync(_state(enabled: false));
        expect(events, ['dispose']);
      },
    );

    test('dispatches tray activation and all menu actions', () {
      final events = <String>[];
      final backend = _FakeTrayBackend();
      final controller = DesktopTrayController(
        backend: backend,
        isWindowHidden: () => false,
        showWindow: () => events.add('show'),
        newDiary: () => events.add('new'),
        syncNow: () => events.add('sync'),
        lockApp: () => events.add('lock'),
        openSettings: () => events.add('settings'),
        requestExit: () => events.add('exit'),
      );

      controller.sync(_state(syncReady: true, appLockEnabled: true));
      backend.onActivate!();
      backend.onAction!(.showWindow);
      backend.onAction!(.newDiary);
      backend.onAction!(.syncNow);
      backend.onAction!(.lockApp);
      backend.onAction!(.settings);
      backend.onAction!(.quit);
      expect(events, [
        'show',
        'show',
        'show',
        'new',
        'sync',
        'lock',
        'show',
        'settings',
        'exit',
      ]);
      controller.dispose();
    });
  });
}
