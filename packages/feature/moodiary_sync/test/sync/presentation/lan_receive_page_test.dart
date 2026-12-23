import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';
import 'package:moodiary_sync/src/data/lan/lan_receiver.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/presentation/lan/desktop_lan_receive_page.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_receive_controller.dart';
import 'package:moodiary_sync/src/presentation/lan/mobile_lan_receive_page.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

import '../fake_lan_crypto.dart';

class _Server extends IHttpServer {
  late HttpServerHandler handle;
  bool stopped = false;

  @override
  int get port => lanDefaultPort;

  @override
  Future<void> start({
    required HttpServerHandler handler,
    int preferredPort = 0,
    String? spoolDir,
    void Function(int, int?)? onBodyProgress,
  }) async {
    handle = handler;
  }

  @override
  Future<void> stop() async {
    stopped = true;
  }
}

void main() {
  for (final desktop in [false, true]) {
    for (final fail in [false, true]) {
      testWidgets(
        '${desktop ? "desktop" : "mobile"} receive stays registered after closing until import ${fail ? "fails" : "succeeds"}',
        (tester) async {
          final server = _Server();
          final crypto = FakeLanCrypto();
          final importResult = Completer<SyncReport>();
          var started = false;
          var registrations = 0;
          var finishes = 0;
          late LanReceiverService service;
          await tester.pumpWidget(
            ProviderScope(
              retry: (_, _) => null,
              overrides: [
                lanReceiverFactoryProvider.overrideWithValue(
                  (onState) => service = LanReceiverService(
                    crypto: crypto,
                    createServer: () => server,
                    onState: onState,
                    appVersion: () async => '1',
                    tempDirPath: 'unused',
                    manifestBuilder: () => throw UnimplementedError(),
                    archiveApplier: (path, password) {
                      started = true;
                      return importResult.future;
                    },
                  ),
                ),
              ],
              child: TranslationProvider(
                child: MuiTestApp(
                  density: desktop
                      ? const MuiDensity.pointer()
                      : const MuiDensity.touch(),
                  home: TransferScope(
                    register: (kind, {cancel, progress}) {
                      expectSync(kind, TransferKind.receive);
                      registrations++;
                      return () {
                        finishes++;
                      };
                    },
                    child: desktop
                        ? const DesktopLanReceivePage()
                        : const MobileLanReceivePage(),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          final handshake = await server.handle(
            HttpServerRequest(
              method: 'GET',
              path: lanHandshakePath,
              body: Uint8List(0),
            ),
          );
          final salt =
              jsonDecode(utf8.decode(handshake.body))['salt'] as String;
          final key = await crypto.deriveKey(salt: salt, pin: service.pin);
          final response = server.handle(
            HttpServerRequest(
              method: 'POST',
              path: lanArchivePath,
              body: Uint8List(0),
              bodyFilePath: 'archive.zip',
              headers: {
                lanAuthHeader: await lanBuildAuthToken(
                  crypto,
                  key,
                  lanArchivePath,
                ),
                lanProtoHeader: '$lanProtoVersion',
              },
            ),
          );
          await tester.pump();
          expect(started, isTrue);
          expect(registrations, 1);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          expect(server.stopped, isTrue);
          expect(finishes, 0);
          if (fail) {
            final failure = expectLater(response, throwsStateError);
            importResult.completeError(StateError('import failed'));
            await failure;
          } else {
            importResult.complete(const SyncReport(elapsed: .zero));
            expect((await response).statusCode, 200);
          }
          await tester.pump();
          expect(finishes, 1);
        },
      );
    }
  }
}
