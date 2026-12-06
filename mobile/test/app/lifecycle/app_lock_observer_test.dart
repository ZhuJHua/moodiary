import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_mobile/app/lifecycle/app_lock_observer.dart';
import 'package:moodiary_mobile/app/router/router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(SecureKVStore.resetForTesting);
    final hasher = AppLockPin.hasher;
    addTearDown(() => AppLockPin.hasher = hasher);
    addTearDown(AppLockPin.clear);
    AppLockPin.hasher = (pin) async => r'$argon2-fake';
    MoodiaryKVs.lockNow.set(true);
  });

  GoRouter buildTestRouter() => GoRouter(
    initialLocation: DiaryHomeRoute.path,
    routes: [
      moodiaryRoute(
        path: DiaryHomeRoute.path,
        builder: (_, _) => const Text('home'),
      ),
      moodiaryRoute(
        path: DiaryRoute.path,
        builder: (_, _) => const Text('diary'),
      ),
      moodiaryRoute(
        path: LockRoute.path,
        builder: (_, _) => const Text('lock'),
      ),
    ],
  );

  testWidgets('push 到日记页时切后台不触发立即上锁，首页切后台触发上锁', (tester) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await AppLockPin.set('1234');
    final router = buildTestRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [appRouterProvider.overrideWithValue(router)],
        child: MuiTestApp.router(
          routerConfig: router,
          builder: (_, child) => AppLockObserver(child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();

    router.push(DiaryRoute.path);
    await tester.pumpAndSettle();
    expect(find.text('diary'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('lock'), findsNothing);
    expect(find.text('diary'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('lock'), findsOneWidget);
  });
}
