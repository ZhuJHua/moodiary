import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/application/re_cipher.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_change_flow.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Routes extends NavigatorObserver {
  late Route<dynamic> last;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    last = route;
  }
}

Future<BuildContext> _openNestedPage(WidgetTester tester, _Routes root) async {
  late BuildContext page;
  await tester.pumpWidget(
    MuiTestApp(
      navigatorObservers: [root],
      home: Navigator(
        onGenerateRoute: (_) => MPageRoute<void>(
          builder: (context) {
            page = context;
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  return page;
}

void main() {
  testWidgets('root progress blocks dismissal and closes only itself', (
    tester,
  ) async {
    final root = _Routes();
    final page = await _openNestedPage(tester, root);
    final work = Completer<int>();
    late ReCipherProgress update;
    var starts = 0;
    final result = showKeyProgress(
      page,
      title: 'key',
      start: (progress) {
        starts++;
        update = progress;
        return work.future;
      },
    );
    final route = root.last;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('0 / ? · ${l10n.sync.keyPreparing}'), findsOneWidget);
    expect(
      tester.widget<MProgressBar>(find.byType(MProgressBar)).value,
      isNull,
    );
    await tester.tapAt(const Offset(1, 1));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(route.isCurrent, isTrue);
    update(3, 4, 'media');
    await tester.pump();
    expect(find.text('3 / 4 · media'), findsOneWidget);
    expect(tester.widget<MProgressBar>(find.byType(MProgressBar)).value, .75);
    final cover = MPageRoute<void>(builder: (_) => const Text('cover'));
    unawaited(root.navigator!.push(cover));
    await tester.pumpAndSettle();
    work.complete(42);
    expect(await result, (value: 42, error: null));
    await tester.pumpAndSettle();
    expect(cover.isCurrent, isTrue);
    expect(route.isActive, isFalse);
    expect(starts, 1);
  });

  for (final finish in [false, true]) {
    testWidgets('removed before build, finishIfDismissed=$finish', (
      tester,
    ) async {
      final root = _Routes();
      final page = await _openNestedPage(tester, root);
      var starts = 0;
      final result = showKeyProgress<int>(
        page,
        title: 'key',
        finishIfDismissed: finish,
        start: (progress) async {
          starts++;
          progress(1, 1, 'done');
          return 7;
        },
      );
      root.navigator!.removeRoute(root.last);
      await tester.pumpAndSettle();
      expect(await result, finish ? (value: 7, error: null) : null);
      expect(starts, finish ? 1 : 0);
    });
  }

  for (final removed in [false, true]) {
    testWidgets('propagates task error, removed=$removed', (tester) async {
      final root = _Routes();
      final page = await _openNestedPage(tester, root);
      final work = Completer<int>();
      late ReCipherProgress update;
      var starts = 0;
      var finished = false;
      final result = showKeyProgress(
        page,
        title: 'key',
        start: (progress) {
          starts++;
          update = progress;
          return work.future;
        },
      ).whenComplete(() => finished = true);
      await tester.pump();
      if (removed) {
        root.navigator!.removeRoute(root.last);
        await tester.pumpAndSettle();
        expect(finished, isFalse);
        update(1, 2, 'late');
      }
      work.completeError(const SyncException('failed'));
      expect(await result, (value: null, error: 'failed'));
      await tester.pumpAndSettle();
      expect(starts, 1);
      expect(find.text('key'), findsNothing);
    });
  }
}
