import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_lint/testing.dart';
import 'package:moodiary_mobile/app/settings/setting_routes.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:mui/mui.dart';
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

  testWidgets('registry includes Dart, mui, and native notices', (
    tester,
  ) async {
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
  });

  testWidgets('handles loading, empty, and error states', (tester) async {
    final stream = StreamController<LicenseEntry>();
    LicenseRegistry.addLicense(() => stream.stream);
    await open(tester);
    expect(find.byType(MSpinner), findsOneWidget);
    expect(find.text('1.2+3'), findsOneWidget);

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
  });

  testWidgets('merges multiple collectors for a package detail view', (
    tester,
  ) async {
    LicenseRegistry.addLicense(() async* {
      yield const _Entry(['Alpha', 'Beta'], [LicenseParagraph('Shared', 0)]);
    });
    LicenseRegistry.addLicense(() async* {
      yield const _Entry(['Beta'], [LicenseParagraph('Extra', 2)]);
    });
    await open(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beta'));
    await tester.pumpAndSettle();
    expect(find.text('Shared'), findsOneWidget);
    expect(find.text('Extra'), findsOneWidget);
  });
}
