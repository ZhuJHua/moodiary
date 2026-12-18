import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_desktop/app/settings/about_settings.dart';
import 'package:moodiary_desktop/app/settings/appearance_settings.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/settings/reminder_settings.dart';
import 'package:moodiary_desktop/app/settings/storage_settings.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/testing.dart';

class _Fonts extends FontController {
  @override
  Future<List<Font>> build() async => [];
}

class _Permission extends Fake implements NotificationPermission {
  @override
  Future<bool> isEnabled() async => true;
}

class _Notifications extends Fake implements ReminderNotifications {
  @override
  Future<bool> isChannelEnabled() async => true;
  @override
  Future<void> setSchedule(Object schedule) async {}
}

class _License extends LicenseEntry {
  @override
  Iterable<String> get packages => ['sample_package'];
  @override
  Iterable<LicenseParagraph> get paragraphs => const [
    LicenseParagraph('MIT License', 0),
    LicenseParagraph('Example text', 0),
  ];
}

void main() {
  setUpAll(setupPluralResolvers);
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
  });
  Future<void> mount(
    WidgetTester tester, {
    TargetPlatform platform = TargetPlatform.windows,
    Brightness brightness = Brightness.light,
    Stream<StorageReport>? reports,
    ReminderService? reminders,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(820, 600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          fontControllerProvider.overrideWith(_Fonts.new),
          if (reports != null)
            storageReportProvider.overrideWith((ref) => reports),
          if (reminders != null)
            reminderServiceProvider.overrideWithValue(reminders),
        ],
        child: TranslationProvider(
          child: MuiTestApp(
            platform: platform,
            brightness: brightness,
            density: const MuiDensity.pointer(),
            home: const DesktopSettingsView(biometricsSupported: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).first);
    await tester.pumpAndSettle();
  }

  for (final platform in [TargetPlatform.windows, TargetPlatform.macOS]) {
    testWidgets('appearance, preview, font and back shortcuts on $platform', (
      tester,
    ) async {
      final mac = platform == TargetPlatform.macOS;
      if (!mac) {
        final locale = LocaleSettings.currentLocale;
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
        addTearDown(() => LocaleSettings.setLocale(locale));
      }
      await mount(
        tester,
        platform: platform,
        brightness: mac ? Brightness.dark : Brightness.light,
      );
      expect(find.text(l10n.desktop.appLanguage), findsOneWidget);
      expect(find.text(l10n.app.moodColors), findsOneWidget);
      await tap(tester, l10n.app.accentTitle);
      expect(find.byType(MSwatchGrid), findsOneWidget);
      await tap(
        tester,
        mac ? l10n.app.accentPreviewLight : l10n.app.accentPreviewDark,
      );
      expect(
        find.text(
          mac ? l10n.app.accentPreviewDark : l10n.app.accentPreviewLight,
        ),
        findsOneWidget,
      );
      final modifier = mac
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.altLeft;
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(
        mac ? LogicalKeyboardKey.bracketLeft : LogicalKeyboardKey.arrowLeft,
      );
      await tester.sendKeyUpEvent(modifier);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopAppearanceSettingsPage), findsOneWidget);
      await tap(tester, l10n.app.fontStyle);
      expect(find.text(l10n.app.fontAdd), findsOneWidget);
      expect(find.text(l10n.desktop.fontSample), findsOneWidget);
    }, variant: TargetPlatformVariant.only(platform));
  }
  testWidgets('diary switches and toolbar additions persist and reset', (
    tester,
  ) async {
    await mount(tester);
    await tap(tester, l10n.desktop.settingsDiaryAndEditor);
    final before = MoodiaryKVs.showWordCount.get();
    await tap(tester, l10n.app.showWordCount);
    expect(MoodiaryKVs.showWordCount.get(), !before!);
    await tap(tester, l10n.editor.toolbar.settingsTitle);
    await tap(tester, l10n.editor.toolbar.bold);
    expect(ToolbarPrefs.load(), contains(ToolbarTool.bold));
    await tap(tester, l10n.editor.toolbar.resetDefault);
    expect(ToolbarPrefs.load(), ToolbarTool.defaults);
  });
  testWidgets(
    'privacy disables idle rules until a PIN is confirmed and enforces cooldown',
    (tester) async {
      final hash = AppLockPin.hasher;
      final verify = AppLockPin.verifier;
      AppLockPin.hasher = (pin) async => '\$argon2id\$test\$$pin';
      AppLockPin.verifier = (_, _) async => false;
      addTearDown(() async {
        await AppLockPin.clear();
        AppLockPin.hasher = hash;
        AppLockPin.verifier = verify;
      });
      await mount(tester);
      await tap(tester, l10n.desktop.settingsPrivacyAndLock);
      expect(find.text(l10n.desktop.lockRules), findsOneWidget);
      await tap(tester, l10n.desktop.lockOnSleepTitle);
      expect(MoodiaryKVs.desktopLockOnSleep.get(), true);
      await tap(tester, l10n.desktop.lockEnableTitle);
      for (final hint in [l10n.desktop.pinNext, l10n.desktop.pinConfirm]) {
        expect(find.text(hint), findsOneWidget);
        await tester.enterText(find.byType(EditableText), '1234');
        await tester.pumpAndSettle();
      }
      expect(find.text(l10n.desktop.lockChangePassword), findsOneWidget);
      await tap(tester, l10n.desktop.lockEnableTitle);
      expect(find.text(l10n.desktop.pinVerify), findsOneWidget);
      for (var i = 0; i < AppLockPin.maxAttempts; i++) {
        await tester.enterText(find.byType(EditableText), '0000');
        await tester.pumpAndSettle();
      }
      expect(find.text(l10n.desktop.pinWait), findsOneWidget);
      await tap(tester, l10n.common.cancel);
      expect(AppLockPin.enabled.value, isTrue);
    },
  );
  testWidgets('reminders add, edit repeat days and delete', (tester) async {
    final service = ReminderService(_Notifications(), _Permission());
    addTearDown(service.dispose);
    await mount(tester, reminders: service);
    await tap(tester, l10n.desktop.reminders);
    expect(find.text(l10n.desktop.noTimes), findsOneWidget);
    await tap(tester, l10n.reminder.add);
    expect(find.byType(DesktopReminderEditSheet), findsOneWidget);
    await tap(tester, l10n.reminder.weekend);
    await tap(tester, l10n.common.save);
    expect(service.enabled, isTrue);
    expect(service.reminders.single.weekdays, {6, 7});
    await tap(tester, service.reminders.single.time);
    await tap(tester, l10n.common.custom);
    expect(find.text(l10n.reminder.weekdayShort.first), findsOneWidget);
    await tap(tester, l10n.reminder.delete);
    await tester.tap(find.text(l10n.reminder.delete).last);
    await tester.pumpAndSettle();
    expect(service.reminders, isEmpty);
  });
  testWidgets(
    'storage disables cleanup while scanning and confirms careful items',
    (tester) async {
      final reports = StreamController<StorageReport>();
      addTearDown(reports.close);
      await mount(tester, reports: reports.stream);
      await tester.tap(find.text(l10n.storage.title));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(DesktopStorageSettingsPage), findsOneWidget);
      expect(find.text(l10n.desktop.scanPending), findsOneWidget);
      reports.add(
        StorageReport(
          bytes: {.image: 512},
          done: StorageArea.values.toSet(),
          area: .image,
          files: 1,
          candidates: {
            .unusedMedia: StorageCandidates([
              const StorageCandidate(
                path: 'example',
                area: .image,
                bytes: 512,
                mediaName: 'example',
              ),
            ]),
          },
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, l10n.storage.unusedMedia);
      await tap(tester, l10n.storage.clean(size: storageSize(512)));
      expect(find.text(l10n.storage.confirmTitle(count: 1)), findsOneWidget);
      await tap(tester, l10n.storage.cancel);
      expect(find.text(l10n.storage.unusedMedia), findsOneWidget);
    },
  );
  testWidgets('about opens searchable package licenses and full text', (
    tester,
  ) async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    LicenseRegistry.addLicense(() => Stream.value(_License()));
    await mount(tester);
    await tap(tester, l10n.app.about);
    await tap(tester, l10n.app.aboutLicenses);
    expect(find.byType(DesktopLicensesSettingsPage), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'other');
    await tester.pumpAndSettle();
    expect(find.text(l10n.app.noLicenses), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'SAMPLE');
    await tester.pumpAndSettle();
    await tap(tester, 'sample_package');
    expect(find.text('Example text'), findsOneWidget);
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tap(tester, l10n.desktop.copyAll);
    expect(copied, 'MIT License\n\nExample text');
    await tester.tap(find.text(l10n.app.about).last);
    await tester.pumpAndSettle();
    expect(find.byType(DesktopAboutSettingsPage), findsOneWidget);
  });
}
