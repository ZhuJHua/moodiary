import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _McpService extends Fake implements McpService {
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
      expect(find.text(l10n.desktop.mcpConflict(port: 54321)), findsOneWidget);
      expect(find.text(l10n.desktop.mcpCopyConfig), findsNothing);
      state.stop();
      await tester.pumpAndSettle();
      expect(find.text(l10n.app.mcpStatusStopped), findsOneWidget);
      expect(find.text(l10n.desktop.mcpCopyConfig), findsOneWidget);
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
      expect(find.text(l10n.desktop.mcpTokenHint), findsOneWidget);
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
              home: const McpPage(),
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
