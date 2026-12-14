import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/router/router.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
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
    desktopWindow.exitBarrier.navigatorKey = ref
        .read(appRouterProvider)
        .routerDelegate
        .navigatorKey;
  },
);
