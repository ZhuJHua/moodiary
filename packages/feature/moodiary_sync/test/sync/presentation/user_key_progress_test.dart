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
    final result = showKeyProgress(
      page,
      title: 'key',
      start: (progress) {
        update = progress;
        return work.future;
      },
    );
    final route = root.last;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('0 / ? · ${l10n.sync.keyPreparing}'), findsOneWidget);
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
  });

  testWidgets('propagates task error cleanly even if route is removed', (
    tester,
  ) async {
    final root = _Routes();
    final page = await _openNestedPage(tester, root);
    final work = Completer<int>();
    late ReCipherProgress update;
    final result = showKeyProgress(
      page,
      title: 'key',
      start: (progress) {
        update = progress;
        return work.future;
      },
    );
    await tester.pump();
    root.navigator!.removeRoute(root.last);
    await tester.pumpAndSettle();
    update(1, 2, 'late');
    work.completeError(const SyncException('failed'));
    expect(await result, (value: null, error: 'failed'));
    await tester.pumpAndSettle();
    expect(find.text('key'), findsNothing);
  });
}
