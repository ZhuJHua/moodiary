import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// 由 mobile/hook/build.dart 在构建期生成。
const _manifest = 'assets/licenses/third_party.json';

void registerThirdPartyLicenses() {
  LicenseRegistry.addLicense(() async* {
    final raw = await rootBundle.loadString(_manifest);
    for (final entry in jsonDecode(raw) as List) {
      final e = entry as Map<String, dynamic>;
      yield LicenseEntryWithLineBreaks(
        (e['packages'] as List).cast<String>(),
        e['text'] as String,
      );
    }
  });
}
