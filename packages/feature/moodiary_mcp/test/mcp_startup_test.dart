import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';

class _Service extends Fake implements McpService {
  int restores = 0;

  @override
  Future<void> restore() async {
    restores++;
  }
}

void main() {
  test('only desktop restores MCP without Android keep-alive', () async {
    final service = _Service();
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [mcpServiceProvider.overrideWithValue(service)],
    );
    final ref = container.read(Provider<Ref>((ref) => ref));
    await mcpStartupContribution.onRestore!(ref);
    expect(ref.read(mcpKeepAliveProvider.exists), isFalse);
    expect(service.restores, Platform.isMacOS || Platform.isWindows ? 1 : 0);
  }, skip: Platform.isAndroid);
}
