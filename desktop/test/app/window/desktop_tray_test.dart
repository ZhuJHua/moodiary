import 'package:flutter/foundation.dart' show ValueChanged, VoidCallback;
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/desktop_tray.dart';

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
