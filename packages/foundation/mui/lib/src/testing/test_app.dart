import 'package:mui/mui.dart';

class MuiTestApp extends StatelessWidget {
  const MuiTestApp({
    super.key,
    required this.home,
    this.brightness = Brightness.light,
    this.density = const MuiDensity.touch(),
    this.accent = MuiAccent.gray,
    this.radii = const MuiRadii(),
    this.platform,
    this.theme,
    this.darkTheme,
    this.themeMode,
    this.themeAnimationStyle,
    this.locale,
    this.builder,
    this.textScaler,
    this.disableAnimations,
    this.highContrast,
    this.padding,
    this.scrollBehavior,
    this.navigatorKey,
    this.navigatorObservers = const [],
    this.hapticsEnabled = true,
    this.hapticsDriver,
  });

  static Widget router({
    required RouterConfig<Object> routerConfig,
    Locale? locale,
    TransitionBuilder? builder,
    TextScaler? textScaler,
    bool? disableAnimations,
    bool? highContrast,
  }) {
    final data = buildMuiTheme(brightness: .light);
    return MuiApp.router(
      routerConfig: routerConfig,
      theme: data,
      locale: locale,
      supportedLocales: _locales(locale),
      builder: _builder(
        builder,
        textScaler: textScaler,
        disableAnimations: disableAnimations,
        highContrast: highContrast,
      ),
    );
  }

  final Widget home;
  final Brightness brightness;
  final MuiDensity density;
  final MuiAccent accent;
  final MuiRadii radii;
  final TargetPlatform? platform;
  final MuiThemeData? theme, darkTheme;
  final MThemeMode? themeMode;
  final AnimationStyle? themeAnimationStyle;
  final Locale? locale;
  final TransitionBuilder? builder;
  final TextScaler? textScaler;
  final bool? disableAnimations, highContrast;
  final EdgeInsets? padding;
  final ScrollBehavior? scrollBehavior;
  final GlobalKey<NavigatorState>? navigatorKey;
  final List<NavigatorObserver> navigatorObservers;
  final bool hapticsEnabled;
  final MHapticsDriver? hapticsDriver;

  @override
  Widget build(BuildContext context) {
    final useDark = switch (themeMode ?? MThemeMode.system) {
      .dark => true,
      .light => false,
      .system =>
        MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark,
    };
    final data =
        (useDark ? darkTheme : null) ??
        theme ??
        buildMuiTheme(
          brightness: brightness,
          density: density,
          accent: accent,
          radii: radii,
        );
    final resolved = platform == null
        ? data
        : data.copyWith(platform: platform);
    return MuiApp(
      home: home,
      theme: resolved,
      themeAnimationStyle: themeAnimationStyle,
      locale: locale,
      supportedLocales: _locales(locale),
      builder: _builder(
        builder,
        textScaler: textScaler,
        padding: padding,
        disableAnimations: disableAnimations,
        highContrast: highContrast,
      ),
      scrollBehavior: scrollBehavior,
      navigatorKey: navigatorKey,
      navigatorObservers: navigatorObservers,
      hapticsEnabled: hapticsEnabled,
      hapticsDriver: hapticsDriver,
    );
  }
}

Iterable<Locale> _locales(Locale? locale) =>
    locale == null ? const [Locale('en'), Locale('zh')] : [locale];

TransitionBuilder _builder(
  TransitionBuilder? builder, {
  TextScaler? textScaler,
  EdgeInsets? padding,
  bool? disableAnimations,
  bool? highContrast,
}) {
  return (context, child) {
    Widget result = builder == null
        ? child!
        : Builder(builder: (context) => builder(context, child));
    if (textScaler != null ||
        padding != null ||
        disableAnimations != null ||
        highContrast != null) {
      result = MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: textScaler,
          padding: padding,
          disableAnimations: disableAnimations,
          highContrast: highContrast,
        ),
        child: result,
      );
    }
    return result;
  };
}
