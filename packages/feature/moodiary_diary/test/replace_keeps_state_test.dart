import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('replace 同路由不同参数：State 存活、栈深不变', (tester) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        moodiaryRoute(path: '/', builder: (_, _) => const Text('home')),
        moodiaryRoute(
          path: '/probe',
          builder: (_, state) => _Probe(state.params['id'] as String),
        ),
      ],
    );
    await tester.pumpWidget(MuiTestApp.router(routerConfig: router));

    unawaited(router.push<void>('/probe', extra: {'id': 'a'}));
    await tester.pumpAndSettle();
    final before = tester.state<_ProbeState>(find.byType(_Probe));
    final pageKey = (ModalRoute.of(before.context)!.settings as Page).key;
    expect(pageKey, router.state.pageKey);
    expect(before.widget.id, 'a');

    router.replace<void>('/probe', extra: {'id': 'b'});
    await tester.pumpAndSettle();
    final after = tester.state<_ProbeState>(find.byType(_Probe));
    expect(identical(before, after), isTrue, reason: 'State 必须跨 replace 存活');
    expect(after.widget.id, 'b');
    expect((ModalRoute.of(after.context)!.settings as Page).key, pageKey);
    expect(after.updates, 1, reason: '新参数应经 didUpdateWidget 送达');

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(_Probe), findsNothing);
  });
}

class _Probe extends StatefulWidget {
  final String id;
  const _Probe(this.id);

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  int updates = 0;

  @override
  void didUpdateWidget(covariant _Probe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) updates++;
  }

  @override
  Widget build(BuildContext context) =>
      Text('probe-${widget.id}', textDirection: .ltr);
}
