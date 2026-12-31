import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_lock/moodiary_lock.dart';
import 'package:moodiary_mobile/app/build_badge.dart';
import 'package:moodiary_mobile/app/di/app_startup.dart';
import 'package:moodiary_mobile/app/di/overrides.dart';
import 'package:moodiary_mobile/app/router/router.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.deferFirstFrame();

  installAppErrorHandlers();
  registerThirdPartyLicenses();

  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: buildMobilePortOverrides(),
      child: AppStartupWidget(onFirstFrameReady: binding.allowFirstFrame),
    ),
  );
}

class AppStartupWidget extends StatelessWidget {
  const AppStartupWidget({super.key, this.onFirstFrameReady});

  final VoidCallback? onFirstFrameReady;

  @override
  Widget build(BuildContext context) => AppStartupFrame(
    startup: appStartupProvider,
    syncWatcher: autoSyncWatcherProvider,
    onFirstFrameReady: onFirstFrameReady,
    errorBuilder: (error, stack) => BuildBadge(
      child: BootFailurePage(error: error, stackTrace: stack),
    ),
    child: const MGlassApp(child: BuildBadge(child: Moodiary())),
  );
}

class Moodiary extends ConsumerWidget {
  const Moodiary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsControllerProvider);
    final palette = ref.watch(kvValueProvider(MoodiaryKVs.moodPalette));
    final hapticsEnabled = ref.watch(
      kvValueProvider(MoodiaryKVs.hapticsEnabled),
    );
    final router = ref.watch(appRouterProvider);
    return SystemLocaleObserver(
      child: ValueListenableBuilder<AppLocale>(
        valueListenable: AppLocaleController.listenable,
        builder: (context, appLocale, _) => MuiApp.router(
          onGenerateTitle: (context) => context.l10n.common.appName,
          routerConfig: router,
          hapticsEnabled: hapticsEnabled,
          builder: (context, child) {
            return MGlassPrivacyOverlay(
              isEnabled: () => MoodiaryKVs.backendPrivacy.get() == true,
              child: MoodPaletteScope(
                palette: MoodPalette.fromName(palette),
                child: ReminderNavigation(
                  router: router,
                  child: AppLockObserver(
                    router: router,
                    child: RouteToastHost(
                      homeBottomInset: MGlassNavBar.barExtent,
                      router: router,
                      child: child!,
                    ),
                  ),
                ),
              ),
            );
          },
          theme: settings.resolveTheme(context),
          locale: appLocale.flutterLocale,
          localizationsDelegates: const [GlobalAppLocalizations.delegate],
          supportedLocales: AppLocaleUtils.supportedLocales,
        ),
      ),
    );
  }
}
