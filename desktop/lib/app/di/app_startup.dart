import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/router/router.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_startup.g.dart';

@Riverpod(keepAlive: true)
Future<void> appStartup(Ref ref) => runAppStartup(ref);

final desktopStartupContribution = StartupContribution(
  onBoot: (ref) {
    desktopWindow.onFlush = ref
        .read(openDiaryRegistryProvider)
        .flushPendingEdits;
  },
  onAppReady: (ref) {
    // Ordinary sync has its own stop-and-quit prompt. Other guarded
    // operations can include a cloud reset or encryption conversion.
    desktopWindow.exitBarrier.cloudWriteInProgress = () =>
        ref.read(syncOperationGuardProvider).isBusy &&
        !ref.read(syncControllerProvider).isRunning;
    desktopWindow.exitBarrier.syncBackend = () =>
        ref.read(syncControllerProvider).running?.backendName;
    desktopWindow.exitBarrier.stopSync = () =>
        ref.read(syncControllerProvider.notifier).stop();
    desktopWindow.exitBarrier.navigatorKey = ref
        .read(appRouterProvider)
        .routerDelegate
        .navigatorKey;
  },
);
