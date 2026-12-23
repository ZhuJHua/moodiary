import 'dart:async' show unawaited;
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_mobile/app/router/router.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_startup.g.dart';

@Riverpod(keepAlive: true)
Future<void> appStartup(Ref ref) => runAppStartup(ref);

final mobileStartupContribution = StartupContribution(
  onBoot: (_) => _configureSystemUi(),
  onAppReady: (ref) => ref.read(appRouterProvider),
);

void _configureSystemUi() {
  if (Platform.isAndroid) {
    unawaited(_enableHighRefreshRate());
  }
  unawaited(SystemChrome.setEnabledSystemUIMode(.edgeToEdge));
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: MColors.transparent,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  applyDeviceOrientationLock();
}

Future<void> _enableHighRefreshRate() async {
  try {
    await FlutterDisplayMode.setHighRefreshRate();
  } catch (error, stack) {
    logger.e('high refresh rate unavailable', error: error, stackTrace: stack);
  }
}
