import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/settings/about_settings.dart';
import 'package:moodiary_desktop/app/settings/appearance_settings.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/settings/general_settings.dart';
import 'package:moodiary_desktop/app/window/exit_barrier.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_local_ai/moodiary_local_ai.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/testing.dart';

class _PausedCleanup extends StorageSelection {
  final pending = Completer<int>();
  List<Reclaimable>? requested;

  @override
  Future<int> clean(List<Reclaimable> confirmed) {
    requested = confirmed;
    return pending.future;
  }
}

class _Repair extends Fake implements DiaryRepository {
  final pending = Completer<DiaryRepairReport>();
  int calls = 0;

  @override
  Future<DiaryRepairReport> repairData() {
    calls++;
    return pending.future;
  }
}

class _Fonts extends FontController {
  @override
  Future<List<Font>> build() async => [];
}

class _Permission extends Fake implements NotificationPermission {
  bool granted = true;
  int requests = 0;
  int openedSettings = 0;

  @override
  Future<bool> isEnabled() async => granted;

  @override
  Future<bool> request() async {
    requests++;
    return granted;
  }

  @override
  Future<void> openSettings() async {
    openedSettings++;
  }
}

class _Notifications extends Fake implements ReminderNotifications {
  final schedules = <Object>[];

  @override
  Future<bool> isChannelEnabled() async => true;
  @override
  Future<void> setSchedule(Object schedule) async {
    schedules.add(schedule);
  }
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
    TargetPlatform platform = TargetPlatform.macOS,
    Brightness brightness = Brightness.light,
    Stream<StorageReport>? reports,
    ExitBarrier? barrier,
    _PausedCleanup? cleanup,
    DiaryRepository? diaries,
    ReminderService? reminders,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(820, 600);
    addTearDown(tester.view.reset);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          fontControllerProvider.overrideWith(_Fonts.new),
          localModelsProvider.overrideWithValue(null),
          if (cleanup != null)
            storageSelectionProvider.overrideWith(() => cleanup),
          if (diaries != null)
            diaryRepositoryProvider.overrideWithValue(diaries),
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
            navigatorKey: navigator,
            builder: barrier == null
                ? null
                : (_, child) => ExitInputGuard(
                    barrier: barrier,
                    child: MToastHost(navigatorKey: navigator, child: child!),
                  ),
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

  testWidgets(
    'general defaults first on macOS; appearance covers display, preview, font and back shortcuts',
    (tester) async {
      await mount(tester, brightness: Brightness.dark);
      expect(find.byType(DesktopGeneralSettingsPage), findsOneWidget);
      expect(find.byType(DesktopAppearanceSettingsPage), findsNothing);
      expect(
        tester.getTopLeft(find.text(l10n.app.sectionPreferences)).dy,
        lessThan(
          tester.getTopLeft(find.text(l10n.app.settingsGeneral).first).dy,
        ),
      );
      expect(
        tester.getTopLeft(find.text(l10n.app.settingsGeneral).first).dy,
        lessThan(
          tester.getTopLeft(find.text(l10n.app.settingsAppearance).first).dy,
        ),
      );
      expect(find.text(l10n.app.appLanguage), findsOneWidget);
      expect(find.text(l10n.desktop.windowSection), findsNothing);
      expect(find.text(l10n.desktop.closeBehaviorTitle), findsNothing);
      expect(find.text(l10n.reminder.sectionTitle), findsOneWidget);

      await tap(tester, l10n.app.settingsAppearance);
      expect(find.byType(DesktopAppearanceSettingsPage), findsOneWidget);
      expect(find.text(l10n.app.themeMode), findsOneWidget);
      expect(find.text(l10n.app.moodColors), findsOneWidget);
      expect(find.text(l10n.app.appLanguage), findsNothing);
      expect(find.text(l10n.desktop.windowSection), findsNothing);
      expect(find.text(l10n.desktop.closeBehaviorTitle), findsNothing);

      await tap(tester, l10n.app.accentTitle);
      expect(find.byType(MSwatchGrid), findsOneWidget);
      await tap(tester, l10n.app.accentPreviewLight);
      expect(find.text(l10n.app.accentPreviewDark), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopAppearanceSettingsPage), findsOneWidget);
      await tap(tester, l10n.app.fontStyle);
      expect(find.text(l10n.app.fontAdd), findsOneWidget);
      expect(find.text(l10n.app.fontSample), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'general shows language and close behavior on Windows; appearance stays visual with back shortcuts',
    (tester) async {
      await mount(tester, platform: TargetPlatform.windows);
      expect(find.byType(DesktopGeneralSettingsPage), findsOneWidget);
      expect(find.text(l10n.app.appLanguage), findsOneWidget);
      expect(find.text(l10n.desktop.windowSection), findsOneWidget);
      expect(find.text(l10n.desktop.closeBehaviorTitle), findsOneWidget);
      expect(find.text(l10n.desktop.closeBehaviorQuit), findsOneWidget);
      expect(MoodiaryKVs.desktopCloseBehavior.get(), 'quit');

      await tester.ensureVisible(find.text(l10n.desktop.closeBehaviorQuit));
      await tap(tester, l10n.desktop.closeBehaviorQuit);
      await tap(tester, l10n.desktop.closeBehaviorTray);
      expect(MoodiaryKVs.desktopCloseBehavior.get(), 'tray');
      expect(find.text(l10n.desktop.closeBehaviorTray), findsOneWidget);

      await tap(tester, l10n.app.settingsAppearance);
      expect(find.byType(DesktopAppearanceSettingsPage), findsOneWidget);
      expect(find.text(l10n.app.themeMode), findsOneWidget);
      expect(find.text(l10n.app.moodColors), findsOneWidget);
      expect(find.text(l10n.app.appLanguage), findsNothing);
      expect(find.text(l10n.desktop.windowSection), findsNothing);
      expect(find.text(l10n.desktop.closeBehaviorTitle), findsNothing);

      await tap(tester, l10n.app.accentTitle);
      expect(find.byType(MSwatchGrid), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopAppearanceSettingsPage), findsOneWidget);

      await tap(tester, l10n.app.fontStyle);
      expect(find.text(l10n.app.fontAdd), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopAppearanceSettingsPage), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  test(
    'about version formats Windows 10, Windows 11, macOS, and fallback cleanly',
    () {
      final pkg = PackageInfo(
        appName: 'Moodiary',
        packageName: 'cn.yooss.moodiary',
        version: '2.10.1',
        buildNumber: '100',
      );
      WindowsDeviceInfo winInfo(int buildNumber) => WindowsDeviceInfo(
        computerName: 'PC',
        numberOfCores: 8,
        systemMemoryInMegabytes: 16384,
        userName: 'user',
        majorVersion: 10,
        minorVersion: 0,
        buildNumber: buildNumber,
        platformId: 2,
        csdVersion: '',
        servicePackMajor: 0,
        servicePackMinor: 0,
        suitMask: 0,
        productType: 1,
        reserved: 0,
        buildLab: '',
        buildLabEx: '',
        digitalProductId: Uint8List(0),
        displayVersion: '24H2',
        editionId: 'Pro',
        installDate: DateTime(2025),
        productId: '',
        productName: 'Windows',
        registeredOwner: '',
        releaseId: '',
        deviceId: '',
      );
      expect(
        formatAboutVersion(pkg, winInfo(26100)),
        '2.10.1 (100) · Windows 11 (26100)',
      );
      expect(
        formatAboutVersion(pkg, winInfo(19045)),
        '2.10.1 (100) · Windows 10 (19045)',
      );
      expect(formatAboutVersion(pkg, BaseDeviceInfo(const {})), '2.10.1 (100)');
    },
  );
  testWidgets('diary switches and toolbar additions persist and reset', (
    tester,
  ) async {
    await mount(tester);
    await tap(tester, l10n.app.settingsDiaryAndEditor);
    final before = MoodiaryKVs.showWordCount.get();
    await tap(tester, l10n.app.showWordCount);
    expect(MoodiaryKVs.showWordCount.get(), !before!);
    await tap(tester, l10n.editor.toolbar.settingsTitle);
    expect(DesktopToolbarPrefs.load(), DesktopToolbarPrefs.defaults);
    final resetBtn = find.widgetWithText(
      MButton,
      l10n.editor.toolbar.resetDefault,
    );
    expect(tester.widget<MButton>(resetBtn).onPressed, isNull);
    await tap(tester, l10n.editor.toolbar.codeBlock);
    expect(DesktopToolbarPrefs.load(), contains(ToolbarTool.codeBlock));
    expect(tester.widget<MButton>(resetBtn).onPressed, isNotNull);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('italic')),
        matching: find.byIcon(LucideIcons.x),
      ),
    );
    await tester.pumpAndSettle();
    expect(DesktopToolbarPrefs.load(), isNot(contains(ToolbarTool.italic)));

    final boldFocus = tester.widget<Focus>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('bold')),
        matching: find.byWidgetPredicate(
          (widget) => widget is Focus && widget.focusNode != null,
        ),
      ),
    );
    boldFocus.focusNode!.requestFocus();
    await tester.pump();
    expect(boldFocus.focusNode!.hasPrimaryFocus, isTrue);
    expect(DesktopToolbarPrefs.load().take(2).toList(), [
      ToolbarTool.bold,
      ToolbarTool.underline,
    ]);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(DesktopToolbarPrefs.load().take(2).toList(), [
      ToolbarTool.underline,
      ToolbarTool.bold,
    ]);
    expect(boldFocus.focusNode!.hasPrimaryFocus, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(DesktopToolbarPrefs.load().take(2).toList(), [
      ToolbarTool.bold,
      ToolbarTool.underline,
    ]);

    await tester.tap(find.text(l10n.editor.toolbar.bold).last);
    await tester.pumpAndSettle();
    expect(DesktopToolbarPrefs.load(), isNot(contains(ToolbarTool.bold)));
    await tap(tester, l10n.editor.toolbar.resetDefault);
    expect(DesktopToolbarPrefs.load(), DesktopToolbarPrefs.defaults);
    expect(tester.widget<MButton>(resetBtn).onPressed, isNull);
  });
  testWidgets(
    'privacy hides lock options until a PIN is confirmed and enforces cooldown',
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
      await tap(tester, l10n.app.settingsPrivacyAndLock);
      expect(find.text(l10n.lock.onSleepTitle), findsNothing);
      expect(find.text(l10n.lock.idleLock), findsNothing);
      await tap(tester, l10n.lock.enableTitle);
      for (final prompt in [l10n.lock.setPassword, l10n.lock.confirmPassword]) {
        expect(find.text(prompt), findsOneWidget);
        await tester.enterText(find.byType(EditableText), '1234');
        await tester.pumpAndSettle();
      }
      expect(find.text(l10n.lock.changePasscodeShort), findsOneWidget);
      expect(find.text(l10n.lock.onSleepTitle), findsOneWidget);
      expect(find.text(l10n.lock.idleLock), findsOneWidget);
      await tap(tester, l10n.lock.enableTitle);
      expect(find.text(l10n.lock.actionPasscodeDisable), findsOneWidget);
      for (var i = 0; i < AppLockPin.maxAttempts; i++) {
        await tester.enterText(find.byType(EditableText), '0000');
        await tester.pumpAndSettle();
      }
      expect(find.text(l10n.lock.authSubtitle), findsOneWidget);
      await tap(tester, l10n.common.cancel);
      expect(AppLockPin.enabled.value, isTrue);
    },
  );
  testWidgets(
    'macOS reminders seed default slot, reconcile OS permission, edit repeat days and delete',
    (tester) async {
      final permission = _Permission()..granted = false;
      final notifications = _Notifications();
      final service = ReminderService(notifications, permission);
      addTearDown(service.dispose);
      await mount(tester, reminders: service);
      await tap(tester, l10n.reminder.sectionTitle);
      expect(find.text(l10n.reminder.noTimes), findsOneWidget);
      expect(service.reminders, isEmpty);

      await tap(tester, l10n.reminder.enable);
      expect(permission.requests, 1);
      expect(service.enabled, isTrue);
      expect(service.reminders.single.time, '21:00');
      expect(find.text(l10n.reminder.notificationsOff), findsOneWidget);

      await tap(tester, l10n.reminder.openSettings);
      expect(permission.openedSettings, 1);

      final beforeGrant = notifications.schedules.length;
      permission.granted = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text(l10n.reminder.notificationsOff), findsNothing);
      expect(notifications.schedules.length, beforeGrant + 1);
      expect(unpackReminderSlots(notifications.schedules.last), hasLength(1));

      await tap(tester, service.reminders.single.time);
      expect(find.byType(DesktopReminderEditSheet), findsOneWidget);
      await tap(tester, l10n.reminder.weekend);
      await tap(tester, l10n.common.save);
      expect(service.reminders.single.weekdays, {6, 7});

      await tap(tester, service.reminders.single.time);
      await tap(tester, l10n.common.custom);
      expect(find.text(l10n.reminder.weekdayShort.first), findsOneWidget);
      await tap(tester, l10n.reminder.delete);
      await tester.tap(find.text(l10n.reminder.delete).last);
      await tester.pumpAndSettle();
      expect(service.reminders, isEmpty);
      expect(find.text(l10n.reminder.noTimes), findsOneWidget);

      await tap(tester, l10n.reminder.add);
      expect(find.byType(DesktopReminderEditSheet), findsOneWidget);
      await tap(tester, l10n.common.save);
      expect(service.reminders, hasLength(1));
    },
  );

  StorageReport unusedMediaReport() => StorageReport(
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
  );

  testWidgets(
    'storage disables cleanup while scanning and confirms careful items',
    (tester) async {
      final reports = StreamController<StorageReport>();
      addTearDown(reports.close);
      await mount(tester, reports: reports.stream);
      await tester.tap(find.text(l10n.storage.title));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(DesktopStoragePage), findsOneWidget);
      expect(find.text(l10n.storage.scanPending), findsOneWidget);
      reports.add(unusedMediaReport());
      await tester.pumpAndSettle();
      await tap(tester, l10n.storage.unusedMedia);
      await tap(tester, l10n.storage.clean(size: storageSize(512)));
      expect(find.text(l10n.storage.confirmTitle(count: 1)), findsOneWidget);
      await tap(tester, l10n.storage.cancel);
      expect(find.text(l10n.storage.unusedMedia), findsOneWidget);
    },
  );
  for (final exiting in [false, true]) {
    testWidgets(
      exiting
          ? 'cleanup confirmed during exit keeps selection and reports no success'
          : 'exit waits for confirmed cleanup in the settings navigator',
      (tester) async {
        final barrier = ExitBarrier(flush: () async => true, reveal: () {});
        final cleanup = _PausedCleanup();
        await mount(
          tester,
          reports: Stream.value(unusedMediaReport()),
          barrier: barrier,
          cleanup: cleanup,
        );
        await tap(tester, l10n.storage.title);
        await tap(tester, l10n.storage.unusedMedia);
        await tap(tester, l10n.storage.clean(size: storageSize(512)));
        expect(find.text(l10n.storage.confirmTitle(count: 1)), findsOneWidget);
        expect(cleanup.requested, isNull);
        final context = tester.element(find.byType(DesktopStoragePage));
        final container = ProviderScope.containerOf(context, listen: false);
        final navigator = Navigator.of(context, rootNavigator: true);
        ExitDecision? decision;
        void quit() {
          unawaited(
            barrier.request().then((value) {
              decision = value;
            }),
          );
        }

        if (exiting) quit();
        navigator.pop(true);
        await tester.pump();
        if (exiting) {
          expect(cleanup.requested, isNull);
          expect(
            container.read(storageSelectionProvider).checked,
            contains(StorageCleanupKind.unusedMedia),
          );
        } else {
          expect(
            cleanup.requested?.single.kind,
            StorageCleanupKind.unusedMedia,
          );
          quit();
          await tester.pump(const Duration(milliseconds: 100));
          expect(decision, isNull);
        }
        cleanup.pending.complete(512);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(decision, ExitDecision.saved);
        expect(
          find.text(l10n.storage.freed(size: storageSize(512))),
          exiting ? findsNothing : findsOneWidget,
        );
        expect(
          find.text(l10n.storage.freed(size: storageSize(0))),
          findsNothing,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('data repair waits for sync, then runs alone and reports', (
    tester,
  ) async {
    final repo = _Repair();
    await mount(
      tester,
      reports: Stream.value(unusedMediaReport()),
      barrier: ExitBarrier(flush: () async => true, reveal: () {}),
      diaries: repo,
    );
    await tap(tester, l10n.storage.title);
    final guard = ProviderScope.containerOf(
      tester.element(find.byType(DesktopStoragePage)),
      listen: false,
    ).read(syncOperationGuardProvider);
    Future<void> start() async {
      await tester.ensureVisible(find.text(l10n.app.repairStart));
      await tap(tester, l10n.app.repairStart);
      await tester.tap(find.text(l10n.app.repairStart).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    final sync = guard.tryAcquire()!;
    await start();
    expect(repo.calls, 0);
    expect(find.text(l10n.sync.statusRunning), findsOneWidget);
    sync.release();

    await start();
    expect(repo.calls, 1);
    expect(guard.isBusy, isTrue);
    repo.pending.complete(
      const DiaryRepairReport(
        scanned: 3,
        changed: 0,
        contentTextFixed: 0,
        mediaFixed: 0,
        reindexed: 3,
      ),
    );
    await tester.pumpAndSettle();
    expect(guard.isBusy, isFalse);
    expect(find.text(l10n.app.repairDoneTitle), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('about opens searchable package licenses and full text', (
    tester,
  ) async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    LicenseRegistry.addLicense(() => Stream.value(_License()));
    await mount(tester);
    await tap(tester, l10n.app.about);
    final aboutScroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(DesktopAboutSettingsPage),
        matching: find.byType(Scrollable),
      ),
    );
    expect(aboutScroll.position.maxScrollExtent, 0.0);
    expect(find.text('赣ICP备2022010939号-4A'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('赣ICP备2022010939号-4A')).dy,
      lessThanOrEqualTo(
        tester.getBottomLeft(find.byType(DesktopAboutSettingsPage)).dy - 24,
      ),
    );
    await tap(tester, l10n.app.aboutLicenses);
    expect(find.byType(DesktopLicenseListSettingsPage), findsOneWidget);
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
    await tap(tester, l10n.app.licenseCopyAll);
    expect(copied, 'MIT License\n\nExample text');
    await tester.tap(find.text(l10n.app.about).last);
    await tester.pumpAndSettle();
    expect(find.byType(DesktopAboutSettingsPage), findsOneWidget);
  });
}
