import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/desktop_tray.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/tray_menu.g.dart';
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

class _FakeTrayMenuHost extends TrayMenuHost {
  final shows = <({List<TrayMenuItemData> items, TrayMenuPalette palette})>[];
  final pending = <Completer<int?>>[];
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
    for (final c in pending) {
      if (!c.isCompleted) c.complete(null);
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

  group('tray palette & NativeDesktopTrayBackend menu', () {
    test('syncs light, dark, and high-contrast mui palettes', () {
      final window = DesktopWindow();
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
      final lightPalette = window.trayPalette!;
      expect(lightPalette.dark, isFalse);
      expect(lightPalette.raised, light.colors.raised.toARGB32());
      expect(lightPalette.dangerSubtle, light.colors.danger.subtle.toARGB32());

      window.syncWindowAppearance(highContrast);
      expect(window.trayPalette, isNot(lightPalette));
      expect(window.trayPalette!.border, highContrast.colors.border.toARGB32());

      window.syncWindowAppearance(dark);
      expect(window.trayPalette!.dark, isTrue);
      expect(window.trayPalette!.raised, dark.colors.raised.toARGB32());
    });

    test(
      'serializes items, resolves live palette, and handles replies',
      () async {
        final host = _FakeTrayMenuHost();
        var theme = buildMuiTheme(brightness: Brightness.light);
        final backend = NativeDesktopTrayBackend(
          host: host,
          resolvePalette: () => trayMenuPaletteFromTheme(theme),
        );
        final entries = buildDesktopTrayMenu(
          _state(syncReady: true, appLockEnabled: true, syncRunning: true),
        );

        final first = backend.showMenu(entries);
        final sent = host.shows.last;
        expect(sent.palette, trayMenuPaletteFromTheme(theme));
        expect(sent.items.where((i) => i.isSeparator), hasLength(3));
        expect(sent.items.where((i) => i.hoverDestructive).map((i) => i.id), [
          DesktopTrayAction.quit.index,
        ]);
        expect(
          sent.items
              .singleWhere((i) => i.id == DesktopTrayAction.syncNow.index)
              .enabled,
          isFalse,
        );
        host.pending.last.complete(DesktopTrayAction.settings.index);
        expect(await first, DesktopTrayAction.settings);

        // Re-evaluates palette on next show and returns null on dismissal.
        theme = buildMuiTheme(brightness: Brightness.dark);
        final second = backend.showMenu(entries);
        expect(host.shows.last.palette, trayMenuPaletteFromTheme(theme));
        host.pending.last.complete(null);
        expect(await second, isNull);
      },
    );

    test('ignores disabled/invalid ids and supersedes stale menus', () async {
      final host = _FakeTrayMenuHost();
      final backend = NativeDesktopTrayBackend(
        host: host,
        resolvePalette: () => trayMenuPaletteFromTheme(
          buildMuiTheme(brightness: Brightness.light),
        ),
      );
      final locked = buildDesktopTrayMenu(
        _state(locked: true, syncReady: true, appLockEnabled: true),
      );

      final disabledPick = backend.showMenu(locked);
      host.pending.last.complete(DesktopTrayAction.settings.index);
      expect(await disabledPick, isNull);

      final invalidPick = backend.showMenu(locked);
      host.pending.last.complete(999);
      expect(await invalidPick, isNull);

      final superseded = backend.showMenu(locked);
      final latest = backend.showMenu(locked);
      host.pending[2].complete(DesktopTrayAction.showWindow.index);
      host.pending[3].complete(DesktopTrayAction.quit.index);
      expect(await superseded, isNull);
      expect(await latest, DesktopTrayAction.quit);

      final hidden = backend.showMenu(locked);
      await backend.hideMenu();
      expect(host.hideCalls, 1);
      expect(await hidden, isNull);
    });
  });

  group('DesktopTrayController Mode 1 lifecycle', () {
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
        expect(controller.isActive, isFalse);
        expect(backend.mounts, 0);

        final initial = _state(syncReady: true, appLockEnabled: true);
        controller.sync(initial);
        controller.sync(initial);
        expect(controller.isActive, isTrue);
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
        expect(controller.isActive, isFalse);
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
