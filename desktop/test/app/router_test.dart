import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/router/router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
