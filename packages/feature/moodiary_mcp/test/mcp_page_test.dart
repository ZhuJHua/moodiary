import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';
import 'package:moodiary_mcp/src/presentation/mcp_settings_controller.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _McpService extends Fake implements McpService {
  final hosts = <Completer<String?>>[];

  @override
  Future<String?> lanHost() {
    final request = Completer<String?>();
    hosts.add(request);
    return request.future;
  }

  final updates = <({int? port, bool? lan})>[];
  @override
  Future<void> updateConfig({int? port, bool? lan}) async {
    updates.add((port: port, lan: lan));
  }

  @override
  Future<String> ensureToken() async => 'sample-token';
}

class _ServerState extends McpServerController {
  @override
  McpServerState build() =>
      const McpServerState(status: .failed, failure: .unknown);
  void stop() => state = const McpServerState(port: 8765);
  void run() => state = McpServerState(
    status: .running,
    port: 8765,
    endpoints: [Uri.parse('http://127.0.0.1:8765/mcp')],
  );
  void failWithBusyPort() => state = const McpServerState(
    status: .failed,
    port: 54321,
    failure: .portInUse,
  );
}

class _McpKeepAlive extends Fake implements McpKeepAlive {
  @override
  Future<List<KeepAlivePermissionStatus>> statuses() async => [];
}

void main() {
  late _McpService service;

  setUpAll(setupPluralResolvers);
  setUp(() {
    service = _McpService();
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    MoodiaryKVs.mcpEnabled.set(true);
    MoodiaryKVs.mcpAllowLan.set(false);
  });

  test(
    'a stale network lookup cannot replace the current LAN address',
    () async {
      MoodiaryKVs.mcpAllowLan.set(true);
      const stopped = McpServerState(port: 8765);
      final controller = McpSettingsController(service);
      addTearDown(controller.dispose);
      controller.refreshHost(stopped);
      controller.refreshHost(stopped);
      service.hosts.last.complete('192.168.1.2');
      await service.hosts.last.future;
      service.hosts.first.complete('192.168.1.1');
      await service.hosts.first.future;
      expect(
        controller.lanUri(stopped),
        Uri.parse('http://192.168.1.2:8765/mcp'),
      );
    },
  );

  test('only changed, valid ports reach the server', () async {
    final controller = McpSettingsController(service);
    addTearDown(controller.dispose);
    for (final value in [
      null,
      'bad',
      '1023',
      '65536',
      '8765',
      '1024',
      '65535',
    ]) {
      await controller.updatePort(value, 8765);
    }
    expect(service.updates.map((item) => item.port), [1024, 65535]);
  });
  test('closing settings during LAN confirmation discards approval', () async {
    final controller = McpSettingsController(service);
    final operation = controller.setLan(true, confirm: () async => true);
    controller.dispose();
    await operation;
    expect(service.updates, isEmpty);
  });
  testWidgets(
    'desktop reports port conflict, shows endpoints and asks before LAN access',
    (tester) async {
      final state = _ServerState();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            mcpServiceProvider.overrideWithValue(service),
            mcpServerStateProvider.overrideWith(() => state),
          ],
          child: TranslationProvider(
            child: const MuiTestApp(
              density: MuiDensity.pointer(),
              brightness: .dark,
              home: DesktopMcpPage(),
            ),
          ),
        ),
      );
      state.failWithBusyPort();
      await tester.pumpAndSettle();
      expect(find.text(l10n.app.mcpPortConflict(port: 54321)), findsOneWidget);
      expect(find.text(l10n.app.mcpCopyConfigShort), findsNothing);
      state.stop();
      await tester.pumpAndSettle();
      expect(find.text(l10n.app.mcpStatusStopped), findsOneWidget);
      expect(find.text(l10n.app.mcpCopyConfigShort), findsOneWidget);
      state.run();
      await tester.pumpAndSettle();
      expect(find.text(l10n.app.mcpStatusRunning), findsOneWidget);
      expect(find.text('http://127.0.0.1:8765/mcp'), findsOneWidget);
      await tester.tap(find.text(l10n.app.mcpLanTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(l10n.app.mcpLanConfirmMessage), findsOneWidget);
      final warning = find.byIcon(LucideIcons.triangleAlert);
      expect(
        tester.widget<Icon>(warning).color,
        tester.element(warning).theme.colors.warning.text,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.mcpAllowLan.get(), isFalse);
      await tester.ensureVisible(find.text(l10n.app.mcpTokenTitle));
      await tester.tap(find.text(l10n.app.mcpTokenTitle));
      await tester.pumpAndSettle();
      expect(find.text('sample-token'), findsOneWidget);
      expect(find.text(l10n.app.mcpTokenHint), findsOneWidget);
    },
  );

  for (final locale in AppLocale.values) {
    testWidgets('${locale.name} shows details only for a busy port', (
      tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(locale));
      await tester.binding.setSurfaceSize(const Size(400, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final state = _ServerState();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            mcpServiceProvider.overrideWithValue(service),
            mcpKeepAliveProvider.overrideWithValue(_McpKeepAlive()),
            mcpServerStateProvider.overrideWith(() => state),
          ],
          child: TranslationProvider(
            child: MuiTestApp(
              locale: locale.flutterLocale,
              home: const MobileMcpPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.app.mcpStatusFailedTitle), findsOneWidget);
      expect(find.text(l10n.common.loadFailed), findsNothing);
      final textCount = find.byType(Text).evaluate().length;

      state.failWithBusyPort();
      await tester.pumpAndSettle();

      expect(find.text(l10n.app.mcpStatusFailedTitle), findsOneWidget);
      expect(find.text(l10n.app.mcpPortInUse(port: 54321)), findsOneWidget);
      expect(find.byType(Text), findsNWidgets(textCount + 1));
      expect(tester.takeException(), isNull);
    });
  }
}
