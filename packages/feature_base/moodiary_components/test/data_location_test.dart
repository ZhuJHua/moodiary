import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/testing.dart';

void main() {
  group('compactDesktopPathLabel', () {
    test('compacts macOS home and sandbox container paths', () {
      expect(
        compactDesktopPathLabel(
          'Data folder: /Users/alice/Library/Containers/cn.yooss.moodiary/Data/Library/Application Support/Moodiary',
        ),
        'Data folder: ~/Library/Containers/…/Library/Application Support/Moodiary',
      );
      expect(
        compactDesktopPathLabel(
          'Data folder: /Users/alice/Library/Application Support/Moodiary',
        ),
        'Data folder: ~/Library/Application Support/Moodiary',
      );
    });

    test('compacts Windows user home paths', () {
      expect(
        compactDesktopPathLabel(
          r'Data folder: C:\Users\Alice\AppData\Roaming\Moodiary',
        ),
        r'Data folder: ~\AppData\Roaming\Moodiary',
      );
      expect(
        compactDesktopPathLabel(r'数据目录：d:\users\bob\AppData\Roaming\Moodiary'),
        r'数据目录：~\AppData\Roaming\Moodiary',
      );
      expect(
        compactDesktopPathLabel(r'Data folder: D:\Portable\Moodiary'),
        r'Data folder: D:\Portable\Moodiary',
      );
    });
  });

  testWidgets(
    'DataLocation uses Explorer copy on Windows and Finder on macOS',
    (tester) async {
      await tester.pumpWidget(
        TranslationProvider(
          child: const MuiTestApp(
            platform: TargetPlatform.windows,
            density: MuiDensity.pointer(),
            home: MScaffold(
              body: DataLocation(
                directory: r'C:\Users\Alice\AppData\Roaming\Moodiary',
              ),
            ),
          ),
        ),
      );
      expect(find.text(l10n.storage.showInExplorer), findsOneWidget);
      expect(find.text(l10n.storage.showInFinder), findsNothing);
      expect(
        find.text(
          l10n.storage.dataDirectory(path: r'~\AppData\Roaming\Moodiary'),
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(
        TranslationProvider(
          child: const MuiTestApp(
            platform: TargetPlatform.macOS,
            density: MuiDensity.pointer(),
            home: MScaffold(
              body: DataLocation(
                directory: '/Users/alice/Library/Application Support/Moodiary',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.storage.showInFinder), findsOneWidget);
      expect(find.text(l10n.storage.showInExplorer), findsNothing);
    },
  );
}
