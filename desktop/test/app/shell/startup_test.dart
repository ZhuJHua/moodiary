import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/window_bar.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'boot failure copies diagnostics and requires acknowledgement before reset',
    (tester) async {
      var resets = 0, quits = 0;
      String? clipboard;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            resetDataActionProvider.overrideWithValue(() async {
              resets++;
            }),
          ],
          child: BootFailurePage(
            density: const MuiDensity.pointer(),
            builder: (_, child) =>
                WindowFrame(showDivider: false, child: child!),
            error: 'broken',
            stackTrace: StackTrace.fromString('trace'),
            onQuit: () => quits++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(WindowFrame), findsOneWidget);
      await tester.tap(find.textContaining('Copy error'));
      await tester.pumpAndSettle();
      expect(clipboard, contains('broken\n\ntrace'));
      await tester.tap(find.textContaining('Erase all data'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('I understand'));
      await tester.pumpAndSettle();
      expect(resets, 0);
      await tester.tap(find.textContaining('Confirm erase'));
      await tester.pumpAndSettle();
      expect(resets, 1);
      expect(find.textContaining('Data cleared.'), findsOneWidget);
      await tester.tap(find.text('退出应用 / Quit'));
      expect(quits, 1);
    },
  );

  testWidgets('migration uses real stage counts, retry and completion states', (
    tester,
  ) async {
    var runs = 0;
    Future<void> show(MigrationPhase phase) async {
      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            density: const MuiDensity.pointer(),
            brightness: .dark,
            home: WindowFrame(
              showDivider: false,
              child: DesktopMigrationContent(
                view: MigrationView(
                  phase: phase,
                  stages: const [MigrationStage.editor, MigrationStage.content],
                  completed: const {MigrationStage.editor},
                  active: phase == .running ? MigrationStage.content : null,
                  failed: phase == .failed ? MigrationStage.content : null,
                  done: 84,
                  total: 128,
                  failures: 0,
                  diaries: 128,
                  categories: 6,
                  start: () {
                    runs++;
                  },
                  shareLog: null,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await show(.landing);
    await tester.tap(find.text(l10n.editor.migrationStart));
    await show(.running);
    expect(find.text('84 / 128'), findsOneWidget);
    expect(
      tester.widget<MProgressBar>(find.byType(MProgressBar)).value,
      84 / 128,
    );
    expect(find.text(l10n.editor.migrationWaiting), findsOneWidget);
    expect(find.byType(MListDivider), findsNWidgets(2));
    await show(.failed);
    await tester.tap(find.text(l10n.editor.migrationRetry));
    expect(runs, 2);
    await show(.done);
    expect(find.text(l10n.editor.migrationEnter), findsOneWidget);
  });
}
