import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/router/router.dart';
import 'package:moodiary_desktop/app/shell/desktop_scope.dart';
import 'package:moodiary_desktop/app/shell/desktop_shell.dart';
import 'package:moodiary_desktop/app/shell/navigation.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_lock/moodiary_lock.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setupPluralResolvers);
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    PlatformService.resetForTesting();
    PlatformService.get().applicationSupportPath = '/moodiary';
    addTearDown(PlatformService.resetForTesting);
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
  });
  testWidgets(
    'root routes open desktop sections and hand settings to the window',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.reset);
      final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = <(String?, Map<String, dynamic>?)>[];
      final nav = DesktopNavigation();
      final host = DesktopDiaryHost(
        nav,
        onOpenSettings: (path, {params}) => settings.add((path, params)),
      );
      addTearDown(nav.dispose);
      late GoRouter router;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            migrationGateProvider.overrideWithBuild(
              (_, _) => (canStartData: true, canEnterHome: true),
            ),
            moodiaryDatabaseProvider.overrideWithValue(db),
            appLockEnabledProvider.overrideWithValue(true),
          ],
          child: TranslationProvider(
            child: Consumer(
              builder: (context, ref, _) {
                router = ref.watch(appRouterProvider);
                return DesktopScope(
                  host: host,
                  child: MuiApp.router(
                    theme: buildMuiTheme(
                      brightness: .light,
                      density: const MuiDensity.pointer(),
                    ),
                    routerConfig: router,
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DesktopLockPage), findsOneWidget);
      tester.widget<DesktopLockView>(find.byType(DesktopLockView)).onVerified();
      await tester.pumpAndSettle();
      expect(find.byType(DesktopShell), findsOneWidget);
      router.go(CalendarRoute.path);
      await tester.pumpAndSettle();
      expect(nav.section, DesktopSection.calendar);
      expect(find.byType(DesktopCalendarPage), findsOneWidget);
      router.go(GeneralRoute.path);
      await tester.pumpAndSettle();
      expect(settings.single.$1, GeneralRoute.path);
      router.go(PrivacyRoute.path);
      await tester.pumpAndSettle();
      expect(settings.last.$1, PrivacyRoute.path);
      const upload = ImportMarkdownRoute(filePaths: ['notes.md']);
      router.go(upload.location, extra: upload.params);
      await tester.pumpAndSettle();
      expect(settings.last.$1, ImportMarkdownRoute.path);
      expect(settings.last.$2, upload.params);
      expect(router.state.uri.path, DiaryHomeRoute.path);
      expect(find.byType(DesktopCalendarPage), findsOneWidget);
    },
  );
  for (final locked in [false, true]) {
    test('desktop routes and initial location with app lock $locked', () {
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [appLockEnabledProvider.overrideWithValue(locked)],
      );
      final router = container.read(appRouterProvider);
      expect(
        router.routeInformationProvider.value.uri.path,
        locked ? LockRoute.path : DiaryHomeRoute.path,
      );
      for (final path in [
        DiaryHomeRoute.path,
        DiaryRoute.path,
        LockRoute.path,
        EditorMigrationRoute.path,
        EditorToolbarSettingRoute.path,
        GeneralRoute.path,
        AppearanceRoute.path,
        MediaRoute.path,
        BackupSyncRoute.path,
        ExportRoute.path,
        McpRoute.path,
        AssistantConversationRoute.path,
      ]) {
        expect(
          router.configuration.findMatch(Uri.parse(path)).error,
          isNull,
          reason: path,
        );
      }
    });
  }
}
