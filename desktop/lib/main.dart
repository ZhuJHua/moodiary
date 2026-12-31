import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_desktop/app/di/app_startup.dart';
import 'package:moodiary_desktop/app/di/overrides.dart';
import 'package:moodiary_desktop/app/router/router.dart';
import 'package:moodiary_desktop/app/shell/desktop_workspace.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/window_bar.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.deferFirstFrame();
  installAppErrorHandlers();
  registerThirdPartyLicenses();
  await desktopWindow.configure(
    buildMuiTheme(brightness: binding.platformDispatcher.platformBrightness),
  );
  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: buildDesktopPortOverrides(),
      child: _MainWindowRoot(binding: binding),
    ),
  );
}

class _MainWindowRoot extends StatelessWidget {
  const _MainWindowRoot({required this.binding});

  final WidgetsBinding binding;

  @override
  Widget build(BuildContext context) {
    return AppStartupFrame(
      startup: appStartupProvider,
      syncWatcher: autoSyncWatcherProvider,
      onFirstFrameReady: () => presentDesktopWindow(
        binding: binding,
        restoreBounds: desktopWindow.restoreBounds,
        show: desktopWindow.completeStartupShow,
      ),
      errorBuilder: (error, stack) => BootFailurePage(
        error: error,
        stackTrace: stack,
        density: const MuiDensity.pointer(),
        builder: (_, child) => WindowFrame(showDivider: false, child: child!),
        onQuit: desktopWindow.requestExit,
      ),
      child: const DesktopApp(),
    );
  }
}

class DesktopApp extends ConsumerStatefulWidget {
  const DesktopApp({super.key});

  @override
  ConsumerState<DesktopApp> createState() => _DesktopAppState();
}

class _DesktopAppState extends ConsumerState<DesktopApp> {
  Brightness? _lastBrightness;
  Color? _lastBackground;

  void _syncMainAppearance(MuiThemeData theme) {
    final brightness = theme.brightness;
    final background = theme.colors.background;
    if (_lastBrightness == brightness && _lastBackground == background) return;
    _lastBrightness = brightness;
    _lastBackground = background;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      desktopWindow.syncWindowAppearance(
        brightness: brightness,
        backgroundColor: background,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsControllerProvider);
    final palette = ref.watch(kvValueProvider(MoodiaryKVs.moodPalette));
    final router = ref.watch(appRouterProvider);
    final theme = settings.resolveTheme(context);
    _syncMainAppearance(theme);
    return SystemLocaleObserver(
      child: ValueListenableBuilder<AppLocale>(
        valueListenable: AppLocaleController.listenable,
        builder: (context, appLocale, _) => MuiApp.router(
          onGenerateTitle: (context) => context.l10n.common.appName,
          routerConfig: router,
          debugShowCheckedModeBanner: false,
          theme: theme,
          locale: appLocale.flutterLocale,
          localizationsDelegates: const [GlobalAppLocalizations.delegate],
          supportedLocales: AppLocaleUtils.supportedLocales,
          builder: (context, child) => MoodPaletteScope(
            palette: MoodPalette.fromName(palette),
            child: DesktopWorkspace(router: router, child: child!),
          ),
        ),
      ),
    );
  }
}
