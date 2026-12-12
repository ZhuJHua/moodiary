import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:mui/src/components/shell/content_defaults.dart';
import 'package:mui/src/foundation/haptics.dart';
import 'package:mui/src/foundation/input_mode.dart';
import 'package:mui/src/foundation/window_class.dart';
import 'package:mui/src/i18n/localizations.dart';
import 'package:mui/src/routes/page_route.dart';
import 'package:mui/src/themes/build.dart';
import 'package:mui/src/themes/theme.dart';
import 'package:mui/src/themes/theme_data.dart';

const _delegates = <LocalizationsDelegate<Object?>>[
  GlobalMuiLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
];

class MuiApp extends StatefulWidget {
  const MuiApp({
    super.key,
    required Widget this.home,
    required this.theme,
    this.navigatorKey,
    this.navigatorObservers = const [],
    this.builder,
    this.onGenerateTitle,
    this.locale,
    this.supportedLocales = const [Locale('en'), Locale('zh')],
    this.localizationsDelegates,
    this.restorationScopeId,
    this.scrollBehavior,
    this.themeAnimationStyle,
    this.hapticsEnabled = true,
    this.hapticsDriver,
    this.debugShowCheckedModeBanner = true,
  }) : routerConfig = null;

  const MuiApp.router({
    super.key,
    required RouterConfig<Object> this.routerConfig,
    required this.theme,
    this.builder,
    this.onGenerateTitle,
    this.locale,
    this.supportedLocales = const [Locale('en'), Locale('zh')],
    this.localizationsDelegates,
    this.restorationScopeId,
    this.scrollBehavior,
    this.themeAnimationStyle,
    this.hapticsEnabled = true,
    this.hapticsDriver,
    this.debugShowCheckedModeBanner = true,
  }) : home = null,
       navigatorKey = null,
       navigatorObservers = const [];

  final Widget? home;
  final RouterConfig<Object>? routerConfig;
  final MuiThemeData theme;
  final GlobalKey<NavigatorState>? navigatorKey;
  final List<NavigatorObserver> navigatorObservers;
  final GenerateAppTitle? onGenerateTitle;
  final Locale? locale;
  final Iterable<Locale> supportedLocales;
  final Iterable<LocalizationsDelegate<dynamic>>? localizationsDelegates;
  final String? restorationScopeId;
  final TransitionBuilder? builder;
  final bool debugShowCheckedModeBanner;
  final ScrollBehavior? scrollBehavior;
  final AnimationStyle? themeAnimationStyle;
  final bool hapticsEnabled;
  final MHapticsDriver? hapticsDriver;

  @override
  State<MuiApp> createState() => _MuiAppState();
}

class _MuiAppState extends State<MuiApp> {
  final _heroController = HeroController();

  Iterable<LocalizationsDelegate<dynamic>> get _localizationsDelegates sync* {
    if (widget.localizationsDelegates case final delegates?) {
      yield* delegates;
    }
    yield* _delegates;
  }

  @override
  void dispose() {
    _heroController.dispose();
    super.dispose();
  }

  Widget _buildRoot(BuildContext context, Widget? child) => AnimatedMuiTheme(
    data: widget.theme,
    duration: widget.themeAnimationStyle?.duration,
    curve: widget.themeAnimationStyle?.curve ?? Curves.linear,
    child: MHapticsScope(
      enabled: widget.hapticsEnabled,
      driver: widget.hapticsDriver,
      child: MInputScope(
        child: MWindowClassScope(
          child: ContentDefaults(
            child: Builder(
              builder: (context) => AnnotatedRegion(
                value: systemOverlayStyleOf(context.theme.brightness),
                child: widget.builder?.call(context, child) ?? child!,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = widget.theme.colors;
    final color = widget.theme.isDark ? colors.background : colors.accent;
    final textStyle = widget.theme.typography.bodyMedium.text;
    final router = widget.routerConfig;
    final app = router == null
        ? WidgetsApp(
            home: widget.home,
            navigatorKey: widget.navigatorKey,
            navigatorObservers: widget.navigatorObservers,
            pageRouteBuilder: <T>(settings, builder) =>
                MPageRoute<T>(settings: settings, builder: builder),
            color: color,
            textStyle: textStyle,
            builder: _buildRoot,
            onGenerateTitle: widget.onGenerateTitle,
            locale: widget.locale,
            supportedLocales: widget.supportedLocales,
            localizationsDelegates: _localizationsDelegates,
            restorationScopeId: widget.restorationScopeId,
            debugShowCheckedModeBanner: widget.debugShowCheckedModeBanner,
          )
        : WidgetsApp.router(
            routerConfig: router,
            color: color,
            textStyle: textStyle,
            builder: _buildRoot,
            onGenerateTitle: widget.onGenerateTitle,
            locale: widget.locale,
            supportedLocales: widget.supportedLocales,
            localizationsDelegates: _localizationsDelegates,
            restorationScopeId: widget.restorationScopeId,
            debugShowCheckedModeBanner: widget.debugShowCheckedModeBanner,
          );
    return ScrollConfiguration(
      behavior: widget.scrollBehavior ?? const _MuiScrollBehavior(),
      child: HeroControllerScope(controller: _heroController, child: app),
    );
  }
}

class _MuiScrollBehavior extends ScrollBehavior {
  const _MuiScrollBehavior();

  @override
  TargetPlatform getPlatform(BuildContext context) =>
      MuiTheme.read(context).platform;

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (axisDirectionToAxis(details.direction) == Axis.horizontal) return child;
    final theme = context.theme;
    if (!theme.platform.isDesktop) return child;
    return RawScrollbar(
      controller: details.controller,
      thickness: theme.density.scrollbarThickness,
      thumbColor: theme.colors.textMuted.withValues(alpha: 0.4),
      radius: const Radius.circular(2),
      minThumbLength: 18,
      mainAxisMargin: 4,
      child: child,
    );
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return switch (getPlatform(context)) {
      TargetPlatform.android => StretchingOverscrollIndicator(
        axisDirection: details.direction,
        clipBehavior: details.decorationClipBehavior ?? Clip.hardEdge,
        child: child,
      ),
      _ => child,
    };
  }
}
