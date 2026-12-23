import 'dart:io';

import 'package:moodiary_startup/moodiary_startup.dart';

import 'mcp_keep_alive.dart';
import 'mcp_service.dart';

final mcpStartupContribution = StartupContribution(
  onRestore: (ref) async {
    if (Platform.isAndroid) await ref.read(mcpKeepAliveProvider).restore();
    if (Platform.isAndroid || Platform.isMacOS || Platform.isWindows) {
      await ref.read(mcpServiceProvider).restore();
    }
  },
);
