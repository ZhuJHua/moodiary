import 'dart:ui';

import 'package:flutter/scheduler.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_mobile/app/boot_failure_page.dart';
import 'package:moodiary_mobile/app/build_badge.dart';
import 'package:moodiary_mobile/app/di/app_startup.dart';
import 'package:moodiary_mobile/app/di/overrides.dart';
import 'package:moodiary_mobile/app/licenses.dart';
import 'package:moodiary_mobile/app/lifecycle/app_lock_observer.dart';
import 'package:moodiary_mobile/app/lifecycle/reminder_navigation.dart';
import 'package:moodiary_mobile/app/router/router.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.deferFirstFrame();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    logger.e(
      'Flutter error',
      error: details.exception,
      stackTrace: details.stack,
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    logger.f('Error', error: error, stackTrace: stack);
    return true;
  };

  registerThirdPartyLicenses();

  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: buildMobilePortOverrides(),
      child: AppStartupWidget(onFirstFrameReady: binding.allowFirstFrame),
    ),
  );
}

class AppStartupWidget extends ConsumerStatefulWidget {
  const AppStartupWidget({super.key, this.onFirstFrameReady});

  final VoidCallback? onFirstFrameReady;

  @override
  ConsumerState<AppStartupWidget> createState() => _AppStartupWidgetState();
}

class _AppStartupWidgetState extends ConsumerState<AppStartupWidget> {
  bool _firstFrameReleased = false;

  void _releaseFirstFrame() {
    if (_firstFrameReleased) return;
    _firstFrameReleased = true;
    widget.onFirstFrameReady?.call();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<void>>(appStartupProvider, (_, next) {
      if (!next.isLoading) _releaseFirstFrame();
    });
    final startup = ref.watch(appStartupProvider);
    if (!startup.isLoading && !_firstFrameReleased) {
      Future<void>.microtask(_releaseFirstFrame);
    }
    return startup.when(
      loading: () => const _StartupPlaceholder(),
      error: (error, stack) => BuildBadge(
        child: BootFailurePage(error: error, stackTrace: stack),
      ),
      data: (_) => MGlassApp(
        child: BuildBadge(
          child: TranslationProvider(
            child: const _EagerInitialization(child: Moodiary()),
          ),
        ),
      ),
    );
  }
}

class _StartupPlaceholder extends StatelessWidget {
  const _StartupPlaceholder();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _EagerInitialization extends ConsumerWidget {
  const _EagerInitialization({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(autoSyncWatcherProvider);
    ref.watch(embedQueueWatcherProvider);
    return child;
  }
}

class Moodiary extends ConsumerStatefulWidget {
  const Moodiary({super.key});

  @override
  ConsumerState<Moodiary> createState() => _MoodiaryState();
}

class _MoodiaryState extends ConsumerState<Moodiary> {
  ThemeData? _previousTheme;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsControllerProvider);
    final preference = switch (ref.watch(
      kvValueProvider(MoodiaryKVs.densityPreference),
    )) {
      'touch' => MuiDensityPreference.touch,
      'pointer' => MuiDensityPreference.pointer,
      _ => MuiDensityPreference.auto,
    };
    final brightness = switch (settings.themeMode) {
      .light => Brightness.light,
      .dark => Brightness.dark,
      .system => MediaQuery.platformBrightnessOf(context),
    };
    final theme = brightness == Brightness.dark
        ? settings.darkTheme
        : settings.lightTheme;
    final previous = _previousTheme;
    _previousTheme = theme;
    final palette = ref.watch(kvValueProvider(MoodiaryKVs.moodPalette));
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.common.appName,
      routerConfig: router,
      builder: (context, child) {
        return MAdaptiveRoot(
          preference: preference,
          onDensityChanged: ref.read(effectiveDensityProvider.notifier).update,
          child: AnnotatedRegion(
            value: systemOverlayStyleOf(brightness),
            // ignore: deprecated_member_use
            child: MaterialUiCompatibilityBridge(
              child: MGlassPrivacyOverlay(
                isEnabled: () => MoodiaryKVs.backendPrivacy.get() == true,
                child: MoodPaletteScope(
                  palette: MoodPalette.fromName(palette),
                  child: ReminderNavigation(
                    child: AppLockObserver(
                      child: _RouteToastHost(router: router, child: child!),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      themeAnimationStyle: previous == null
          ? null
          : MuiThemeAnimation.forDensityChange(previous, theme),
      theme: settings.lightTheme,
      darkTheme: settings.darkTheme,
      locale: TranslationProvider.of(context).flutterLocale,
      themeMode: settings.themeMode,
      localizationsDelegates: const [
        ...GlobalMaterialLocalizations.delegates,
        GlobalMuiLocalizations.delegate,
      ],
      supportedLocales: AppLocaleUtils.supportedLocales,
    );
  }
}

/// Mounts [MToastHost] for the current route: toasts hide behind the lock
/// screen and clear the home nav bar. The router notifies while the first
/// frame is still building, so route changes landing mid-build are applied
/// after that frame instead of calling setState during build.
class _RouteToastHost extends StatefulWidget {
  const _RouteToastHost({required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  State<_RouteToastHost> createState() => _RouteToastHostState();
}

class _RouteToastHostState extends State<_RouteToastHost> {
  String? _path;

  String? _currentPath() => widget
      .router
      .routerDelegate
      .currentConfiguration
      .lastOrNull
      ?.matchedLocation;

  @override
  void initState() {
    super.initState();
    _path = _currentPath();
    widget.router.routerDelegate.addListener(_onRouteChanged);
  }

  @override
  void didUpdateWidget(_RouteToastHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_onRouteChanged);
      widget.router.routerDelegate.addListener(_onRouteChanged);
      _path = _currentPath();
    }
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  void _onRouteChanged() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) => _syncPath());
    } else {
      _syncPath();
    }
  }

  void _syncPath() {
    final next = _currentPath();
    if (!mounted || next == _path) return;
    setState(() => _path = next);
  }

  @override
  Widget build(BuildContext context) => MToastHost(
    navigatorKey: widget.router.routerDelegate.navigatorKey,
    obscured: _path == LockRoute.path,
    bottomInset:
        _path == DiaryHomeRoute.path &&
            MWindowClass.of(context) == MWindowClass.compact
        ? MGlassNavBar.barExtent
        : 0,
    child: widget.child,
  );
}
