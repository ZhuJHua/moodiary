import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:mui/mui.dart' show MButton;

void main() {
  testWidgets('desktop quit is disabled only while reset runs', (tester) async {
    final reset = Completer<void>();
    var quits = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          resetDataActionProvider.overrideWithValue(() => reset.future),
        ],
        child: BootFailurePage(
          error: 'failure',
          stackTrace: StackTrace.empty,
          onQuit: () => quits++,
        ),
      ),
    );
    final quit = find.text(l10n.editor.migrationExit);
    await tester.tap(quit);
    expect(quits, 1);
    await tester.tap(find.textContaining('Erase all data'));
    await tester.pump();
    await tester.tap(find.textContaining('Tap again to confirm'));
    await tester.pump();
    final button = tester.widget<MButton>(
      find.ancestor(of: quit, matching: find.byType(MButton)),
    );
    expect(button.onPressed, isNull);
    reset.completeError(StateError('reset failed'));
    await tester.pumpAndSettle();
    await tester.tap(quit);
    expect(quits, 2);
  });

  testWidgets('desktop can quit after a completed reset', (tester) async {
    var quits = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [resetDataActionProvider.overrideWithValue(() async {})],
        child: BootFailurePage(
          error: 'failure',
          stackTrace: StackTrace.empty,
          onQuit: () => quits++,
        ),
      ),
    );
    await tester.tap(find.textContaining('Erase all data'));
    await tester.pump();
    await tester.tap(find.textContaining('Tap again to confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.editor.migrationExit));
    expect(quits, 1);
  });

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
