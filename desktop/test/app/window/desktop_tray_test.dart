import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/desktop_tray.dart';
import 'package:mui/mui.dart';

class _FakeTrayBackend implements DesktopTrayBackend {
  int mounts = 0, updates = 0, disposes = 0;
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
  newDiaryLabel: 'New Diary',
  syncNowLabel: 'Sync Now',
  lockAppLabel: 'Lock App',
  settingsLabel: 'Settings…',
  quitLabel: quitLabel,
);

void main() {
  group('buildDesktopTrayMenu', () {
    test(
      'builds sections and omits middle section without double dividers',
      () {
        expect(
          buildDesktopTrayMenu(_state(syncReady: true, appLockEnabled: true)),
          const [
            DesktopTrayItem(action: .showWindow, label: 'Show Moodiary'),
            DesktopTrayItem(action: .newDiary, label: 'New Diary'),
            DesktopTraySeparator(),
            DesktopTrayItem(action: .syncNow, label: 'Sync Now'),
            DesktopTrayItem(action: .lockApp, label: 'Lock App'),
            DesktopTraySeparator(),
            DesktopTrayItem(action: .settings, label: 'Settings…'),
            DesktopTraySeparator(),
            DesktopTrayItem(action: .quit, label: 'Quit Moodiary'),
          ],
        );
        expect(buildDesktopTrayMenu(_state()), const [
          DesktopTrayItem(action: .showWindow, label: 'Show Moodiary'),
          DesktopTrayItem(action: .newDiary, label: 'New Diary'),
          DesktopTraySeparator(),
          DesktopTrayItem(action: .settings, label: 'Settings…'),
          DesktopTraySeparator(),
          DesktopTrayItem(action: .quit, label: 'Quit Moodiary'),
        ]);
      },
    );

    test(
      'disables sync while running and interactive items when locked/gated',
      () {
        final syncing = buildDesktopTrayMenu(
          _state(syncReady: true, syncRunning: true),
        ).whereType<DesktopTrayItem>();
        expect(
          syncing.singleWhere((i) => i.action == .syncNow).enabled,
          isFalse,
        );
        expect(
          syncing.singleWhere((i) => i.action == .newDiary).enabled,
          isTrue,
        );

        for (final state in [
          _state(locked: true, syncReady: true, appLockEnabled: true),
          _state(gate: true, syncReady: true, appLockEnabled: true),
        ]) {
          expect(
            {
              for (final item in buildDesktopTrayMenu(
                state,
              ).whereType<DesktopTrayItem>())
                item.action: item.enabled,
            },
            {
              DesktopTrayAction.showWindow: true,
              DesktopTrayAction.newDiary: false,
              DesktopTrayAction.syncNow: false,
              DesktopTrayAction.lockApp: false,
              DesktopTrayAction.settings: false,
              DesktopTrayAction.quit: true,
            },
          );
        }
      },
    );
  });

  group('DesktopTrayController lifecycle', () {
    test(
      'mounts only in tray mode, updates on changes, and disposes cleanly',
      () {
        final backend = _FakeTrayBackend();
        final controller = DesktopTrayController(
          backend: backend,
          isWindowHidden: () => false,
          showWindow: () {},
          newDiary: () {},
          syncNow: () {},
          lockApp: () {},
          openSettings: () {},
          requestExit: () {},
        );

        controller.sync(_state(enabled: false));
        expect(backend.mounts, 0);

        final initial = _state(syncReady: true, appLockEnabled: true);
        controller.sync(initial);
        controller.sync(initial);
        expect(backend.mounts, 1);
        expect(backend.updates, 0);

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
        controller.sync(_state());
        expect(backend.disposes, 1);
        expect(backend.mounts, 1);
      },
    );

    test('reveals hidden window before disposing when switching to quit', () {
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
      controller.sync(_state(enabled: false));
      expect(hidden, isFalse);
      expect(events, ['mount', 'show', 'dispose']);

      // Already visible window is not shown again when disabling tray.
      controller.sync(_state());
      events.clear();
      controller.sync(_state(enabled: false));
      expect(events, ['dispose']);
    });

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
      for (final action in DesktopTrayAction.values) {
        backend.onAction!(action);
      }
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
