import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_lint/testing.dart';
import 'package:moodiary_mobile/app/licenses.dart';
import 'package:moodiary_mobile/app/settings/setting_routes.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/testing.dart';

class _Entry extends LicenseEntry {
  const _Entry(this.packages, this.paragraphs);
  @override
  final List<String> packages;
  @override
  final List<LicenseParagraph> paragraphs;
}

void main() {
  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      routes: [
        moodiaryRoute(
          path: '/',
          builder: (context, _) => MButton(
            label: 'Open',
            onPressed: () =>
                const LicensesRoute(version: '1.2+3').push(context),
          ),
        ),
        ...settingRoutes(),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      TranslationProvider(child: MuiTestApp.router(routerConfig: router)),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  setUp(LicenseRegistry.reset);
  tearDown(LicenseRegistry.reset);

  testWidgets(
    'the registry includes Dart packages, mui notices and native notices',
    (tester) async {
      const manifest = 'assets/licenses/third_party.json';
      final muiEntries = jsonDecode(
        File('$repoRoot/packages/foundation/mui/third_party.json')
            .readAsStringSync(),
      ) as List;
      final mergedManifest = jsonEncode([
        ...muiEntries,
        {
          'packages': ['Native library'],
          'text': 'Native notice',
        },
      ]);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        expect(
          utf8.decode(
            message!.buffer.asUint8List(
              message.offsetInBytes,
              message.lengthInBytes,
            ),
          ),
          manifest,
        );
        return ByteData.sublistView(utf8.encode(mergedManifest));
      });
      try {
        await rootBundle.loadString(manifest);
      } finally {
        messenger.setMockMessageHandler('flutter/assets', null);
      }
      addTearDown(() => rootBundle.evict(manifest));
      LicenseRegistry.addLicense(() async* {
        yield const LicenseEntryWithLineBreaks(['Dart library'], 'Dart notice');
      });
      registerThirdPartyLicenses();
      await open(tester);
      await tester.pumpAndSettle();
      for (final name in [
        'Dart library',
        'Dosis',
        'QWeather Icons',
        'Radix Colors 3.3.0',
        'Native library',
      ]) {
        expect(find.text(name), findsOneWidget);
      }
    },
  );

  testWidgets(
    'registry loading, empty and error retain application information',
    (tester) async {
      final stream = StreamController<LicenseEntry>();
      LicenseRegistry.addLicense(() => stream.stream);
      await open(tester);
      expect(find.byType(MSpinner), findsOneWidget);
      expect(find.text('1.2+3'), findsOneWidget);
      expect(find.text('Moodiary'), findsOneWidget);
      expect(find.byType(MoodiaryLogo), findsOneWidget);
      expect(
        find.textContaining('GNU Affero General Public License'),
        findsOneWidget,
      );
      await stream.close();
      await tester.pumpAndSettle();
      expect(find.text(l10n.app.noLicenses), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      LicenseRegistry.reset();
      LicenseRegistry.addLicense(
        () => Stream.error(StateError('license unavailable')),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.common.loadFailed), findsOneWidget);
    },
  );

  testWidgets('multiple collectors, packages and paragraphs', (tester) async {
    LicenseRegistry.addLicense(() async* {
      yield const _Entry(['Alpha', 'Beta'], [LicenseParagraph('Shared', 0)]);
    });
    LicenseRegistry.addLicense(() async* {
      yield _Entry(
        ['Beta'],
        [
          const LicenseParagraph('Indented', 2),
          const LicenseParagraph('Centered', LicenseParagraph.centeredIndent),
          for (var index = 0; index < 200; index++)
            LicenseParagraph('Paragraph $index', 0),
        ],
      );
    });
    await open(tester);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (
      var step = 0;
      step < 6 &&
          FocusManager.instance.primaryFocus?.context
                  ?.findAncestorWidgetOfExactType<MListTile>()
                  ?.title !=
              'Beta';
      step++
    ) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsNothing);
    expect(find.text('Shared'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Indented')).dx,
      greaterThan(tester.getTopLeft(find.text('Shared')).dx),
    );
    expect(
      tester.widget<Text>(find.text('Centered')).textAlign,
      TextAlign.center,
    );
    expect(find.text('Paragraph 199'), findsNothing);
    final detail = tester.widget<Scrollable>(
      find.ancestor(of: find.text('Shared'), matching: find.byType(Scrollable)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(detail.controller!.offset, greaterThan(0));
    await tester.scrollUntilVisible(
      find.text('Paragraph 199'),
      500,
      scrollable: find.byWidget(detail),
    );
    expect(find.text('Paragraph 199'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);
  });
}
