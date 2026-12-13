import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

class PlatformService {
  static PlatformService _instance = ._internal();

  factory PlatformService.get() => _instance;

  @visibleForTesting
  static void resetForTesting() => _instance = ._internal();

  PlatformService._internal();

  late final Directory applicationSupportDirectory;

  late final String applicationSupportPath;

  late final Directory applicationCacheDirectory;

  late final String applicationCachePath;

  Future<void> init() async {
    final (supportDir, cacheDir) = await (
      getApplicationSupportDirectory(),
      getApplicationCacheDirectory(),
    ).wait;

    applicationSupportDirectory = supportDir;
    applicationSupportPath = supportDir.path;
    applicationCacheDirectory = cacheDir;
    applicationCachePath = cacheDir.path;
  }
}
