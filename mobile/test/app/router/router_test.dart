import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_mobile/app/router/route_error_page.dart';
import 'package:moodiary_mobile/app/router/router.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _PushObserver extends NavigatorObserver {
  RouteSettings? lastPush;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastPush = route.settings;
  }
}

void main() {
  group('route tree config', () {
    testWidgets(
      'changing locale updates the title and preserves the pushed route',
      (tester) async {
        const details = Key('details');
        final router = GoRouter(
          routes: [
            moodiaryRoute(path: '/', builder: (_, _) => const Text('home')),
            moodiaryRoute(
              path: '/details',
              builder: (_, _) => const MField(key: details),
            ),
          ],
        );
        addTearDown(router.dispose);
        final theme = buildMuiTheme(brightness: .light);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        Future<void> show(Locale locale) async {
          await tester.pumpWidget(
            MuiApp.router(
              routerConfig: router,
              theme: theme,
              locale: locale,
              onGenerateTitle: (context) => context.muiL10n.cancel,
              builder: (context, child) {
                expect(HeroControllerScope.maybeOf(context), isNotNull);
                return child!;
              },
            ),
          );
          await tester.pumpAndSettle();
        }

        await show(const Locale('en'));
        expect(tester.widget<Title>(find.byType(Title)).title, 'Cancel');
        router.push<void>('/details');
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(details), 'draft');
        final route = ModalRoute.of(tester.element(find.byKey(details)));
        await show(const Locale('zh'));
        expect(tester.widget<Title>(find.byType(Title)).title, '取消');
        final context = tester.element(find.byKey(details));
        expect(ModalRoute.of(context), same(route));
        expect(context.muiL10n.cancel, '取消');
        expect(find.text('draft'), findsOneWidget);
        expect(MediaQuery.textScalerOf(context).scale(12), 18);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('home'), findsOneWidget);
      },
    );
    testWidgets(
      'observer receives page metadata and push returns the popped result',
      (tester) async {
        final observer = _PushObserver();
        final router = GoRouter(
          observers: [observer],
          routes: [
            moodiaryRoute(path: '/', builder: (_, _) => const Text('home')),
            moodiaryRoute(
              path: '/probe',
              name: 'probe',
              builder: (context, state) =>
                  Text(GoRouterState.of(context).params['id'] as String),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(MuiTestApp.router(routerConfig: router));
        await tester.pumpAndSettle();
        expect(observer.lastPush!.name, '/');
        final result = router.push<int>(
          '/probe?filter=all',
          extra: {'id': 'detail'},
        );
        await tester.pumpAndSettle();
        expect(find.text('detail'), findsOneWidget);
        final page = observer.lastPush! as Page;
        expect(page.name, 'probe');
        expect(page.arguments, {'filter': 'all'});
        expect(page.key, router.state.pageKey);
        expect(page.restorationId, router.state.pageKey.value);
        router.pop(42);
        await tester.pumpAndSettle();
        expect(await result, 42);
      },
    );
    testWidgets('unknown location lands on our own error page', (tester) async {
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          migrationGateProvider.overrideWithBuild(
            (ref, notifier) => (canStartData: true, canEnterHome: true),
          ),
        ],
      );
      final router = container.read(appRouterProvider)
        ..go('/definitely-not-a-route');
      await tester.pumpWidget(
        TranslationProvider(child: MuiTestApp.router(routerConfig: router)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(RouteErrorPage), findsOneWidget);
      final page =
          ModalRoute.of(tester.element(find.byType(RouteErrorPage)))!.settings
              as MPage;
      expect(page.restorationId, (page.key! as ValueKey<String>).value);
      expect(find.text('/definitely-not-a-route'), findsOneWidget);
    });
  });

  group('migration gate redirect', () {
    for (final canEnterHome in [false, true]) {
      testWidgets('router follows migration gate: canEnterHome=$canEnterHome', (
        tester,
      ) async {
        final container = ProviderContainer.test(
          retry: (_, _) => null,
          overrides: [
            migrationGateProvider.overrideWithBuild(
              (_, _) => (canStartData: true, canEnterHome: canEnterHome),
            ),
          ],
        );
        final router = container.read(appRouterProvider);
        const host = Key('route-parser');
        await tester.pumpWidget(const SizedBox(key: host));
        final context = tester.element(find.byKey(host));
        for (final (path, gated) in [
          (DiaryHomeRoute.path, EditorMigrationRoute.path),
          (DiarySearchRoute.path, EditorMigrationRoute.path),
          (EditorMigrationRoute.path, EditorMigrationRoute.path),
          (LockRoute.path, LockRoute.path),
        ]) {
          final matches = await router.routeInformationParser
              .parseRouteInformationWithDependencies(
                RouteInformation(uri: Uri.parse(path)),
                context,
              );
          expect(matches.error, isNull);
          expect(matches.uri.path, canEnterHome ? path : gated, reason: path);
        }
      });
    }
  });

  test('params 只放 JSON 标量：go_router 恢复状态时会 json.encode', () {
    const routes = <MoodiaryRouteBase>[
      DiaryRoute(diaryId: 'abc'),
      DiaryRoute(diaryId: 'x', edit: true),
      NewDiaryRoute(categoryId: 'c1'),
      ShareRoute(diaryId: 'd2'),
      LockRoute(lockType: 'pause'),
      DiaryGraphRoute(diaryId: 'd3'),
      ExportFormatRoute(format: 'pdf'),
      AssistantConversationRoute(sessionId: 's1', title: '周三'),
      AssistantConversationRoute(citedDiaryId: 'd1'),
      AssistantProviderEditRoute(id: 'p1', presetId: 'openai'),
    ];

    for (final route in routes) {
      final params = route.params!;
      for (final entry in params.entries) {
        expect(
          entry.value,
          anyOf(isNull, isA<String>(), isA<bool>(), isA<num>()),
          reason: '${route.runtimeType}.${entry.key} 不是 JSON 标量',
        );
      }
      expect(() => json.encode(params), returnsNormally);
    }
  });
}
