import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_mobile/app/boot_failure_page.dart';
import 'package:moodiary_mobile/app/di/bootstrap.dart';
import 'package:moodiary_platform/moodiary_platform.dart';

void main() {
  testWidgets('启动未完成也能二次确认并清空数据', (tester) async {
    var resets = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          resetDataActionProvider.overrideWithValue(() async {
            resets++;
          }),
        ],
        child: const BootFailurePage(
          error: 'failure',
          stackTrace: StackTrace.empty,
        ),
      ),
    );
    await tester.tap(find.textContaining('Erase all data'));
    await tester.pump();
    expect(resets, 0);
    await tester.tap(find.textContaining('Tap again to confirm'));
    await tester.pumpAndSettle();
    expect(resets, 1);
    expect(find.textContaining('Data cleared.'), findsOneWidget);
  });
  testWidgets('复制完整诊断，有日志路径时附上路径', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = call.arguments['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    addTearDown(PlatformService.resetForTesting);
    Future<void> copy() async {
      await tester.pumpWidget(
        ProviderScope(
          child: BootFailurePage(
            error: 'failure',
            stackTrace: StackTrace.fromString('trace'),
          ),
        ),
      );
      await tester.tap(find.text('复制错误信息 / Copy error'));
      await tester.pump();
      expect(find.text('已复制 / Copied'), findsOneWidget);
    }

    await copy();
    expect(copied, 'Error: failure\n\ntrace');
    await tester.pumpWidget(const SizedBox.shrink());
    PlatformService.get().applicationSupportPath = '/support';
    await copy();
    expect(copied, 'Error: failure\n\ntrace\n\n日志 / Log: /support/error.log');
  });
}
