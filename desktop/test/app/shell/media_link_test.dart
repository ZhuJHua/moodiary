import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/shell/desktop_scope.dart';
import 'package:moodiary_desktop/app/shell/media_link.dart';
import 'package:moodiary_desktop/app/shell/navigation.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  for (final settings in [false, true]) {
    testWidgets(
      'media link selects the file in the main workspace from ${settings ? 'settings' : 'the router'}',
      (tester) async {
        final nav = DesktopNavigation();
        addTearDown(nav.dispose);
        final router = GoRouter(
          routes: [
            moodiaryRoute(
              path: DiaryHomeRoute.path,
              builder: (_, _) => const Text('home'),
            ),
            ...desktopMediaRoutes(inSettings: settings),
          ],
        );
        addTearDown(router.dispose);
        final app = MuiTestApp.router(routerConfig: router);
        await tester.pumpWidget(
          DesktopScope(
            host: DesktopDiaryHost(nav, onOpenSettings: (_, {params}) {}),
            child: settings
                ? MuiTestApp(
                    home: Builder(
                      builder: (context) => MButton(
                        label: 'modal',
                        onPressed: () =>
                            MSheet.show<void>(context, builder: (_) => app),
                      ),
                    ),
                  )
                : app,
          ),
        );
        if (settings) {
          await tester.tap(find.text('modal'));
          await tester.pumpAndSettle();
        }
        const link = MediaDetailRoute(
          type: 'file',
          name: 'report.bin',
          diaryId: '17',
          date: 0,
        );
        router.go(link.location, extra: link.params);
        await tester.pumpAndSettle();
        expect(nav.section, DesktopSection.media);
        expect(nav.mediaRequest?.type, MediaType.file);
        expect(nav.mediaRequest?.diaryId, '17');
        expect(nav.mediaRequest?.fileName, 'report.bin');
        expect(find.text(settings ? 'modal' : 'home'), findsOneWidget);
      },
    );
  }
}
