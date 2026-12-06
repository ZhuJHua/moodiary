import 'package:flutter/widgets.dart';
import 'package:m3_color_utilities/m3_color_utilities.dart'
    show
        Blend,
        DynamicScheme,
        Hct,
        SchemeExpressive,
        SchemeMonochrome,
        SchemeNeutral,
        SchemeTonalSpot,
        SchemeVibrant,
        SpecVersion,
        TonalPalette;
import 'package:mui/src/themes/colors.dart';
import 'package:mui/src/themes/value.dart';

/// The Material color spec seeded themes are resolved against.
const SpecVersion muiColorSpec = SpecVersion.spec2025;

/// How a seeded accent spreads into the scheme (a 2025 spec variant).
enum MuiColorStyle { tonalSpot, neutral, vibrant, expressive }

@immutable
class MuiAccent with MuiValue {
  const MuiAccent.neutral() : seed = null, style = MuiColorStyle.tonalSpot;

  const MuiAccent.seeded(
    Color this.seed, {
    this.style = MuiColorStyle.tonalSpot,
  });

  final Color? seed;
  final MuiColorStyle style;

  bool get isNeutral => seed == null;

  @override
  List<Object?> get props => [seed, style];
}

/// Coordinates semantic fills with the accent while preserving neutral themes.
extension MuiColorHarmonization on MuiColors {
  Color harmonize(Color fill) {
    final accent = primary.toARGB32();
    if (Hct.fromInt(accent).chroma < 6) return fill;
    return Color(Blend.harmonize(fill.toARGB32(), accent));
  }
}

/// A status color with the same four roles as the error family.
@immutable
class MuiStatusColors with MuiValue {
  const MuiStatusColors({
    required this.color,
    required this.onColor,
    required this.container,
    required this.onContainer,
  });

  final Color color;
  final Color onColor;
  final Color container;
  final Color onContainer;

  static MuiStatusColors lerp(MuiStatusColors a, MuiStatusColors b, double t) =>
      MuiStatusColors(
        color: Color.lerp(a.color, b.color, t)!,
        onColor: Color.lerp(a.onColor, b.onColor, t)!,
        container: Color.lerp(a.container, b.container, t)!,
        onContainer: Color.lerp(a.onContainer, b.onContainer, t)!,
      );

  @override
  List<Object?> get props => [color, onColor, container, onContainer];
}

/// The 2025 spec's *Dim roles: at least 5 tones from their base role and
/// 4.5:1 on surfaceContainerHigh. Fills for pressed and hovered states, and
/// accent text on raised containers.
@immutable
class MuiDimColors with MuiValue {
  const MuiDimColors({
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.error,
  });

  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color error;

  static MuiDimColors lerp(MuiDimColors a, MuiDimColors b, double t) =>
      MuiDimColors(
        primary: Color.lerp(a.primary, b.primary, t)!,
        secondary: Color.lerp(a.secondary, b.secondary, t)!,
        tertiary: Color.lerp(a.tertiary, b.tertiary, t)!,
        error: Color.lerp(a.error, b.error, t)!,
      );

  @override
  List<Object?> get props => [primary, secondary, tertiary, error];
}

enum MuiStatus {
  info(Color(0xFF0053DB)),
  success(Color(0xFF1E7F4F)),
  warning(Color(0xFFB97A00));

  const MuiStatus(this.hueSource);

  /// Only the hue is used; tones and chroma come from the error family.
  final Color hueSource;
}

/// The standard color roles and their semantic companions.
typedef MuiColorRoles = ({
  MuiColors scheme,
  MuiDimColors dim,
  Map<MuiStatus, MuiStatusColors> status,
});

MuiColors resolveColorScheme(
  Brightness brightness,
  MuiAccent accent, {
  double contrastLevel = 0,
}) =>
    resolveColorRoles(brightness, accent, contrastLevel: contrastLevel).scheme;

MuiColorRoles resolveColorRoles(
  Brightness brightness,
  MuiAccent accent, {
  double contrastLevel = 0,
}) {
  final isDark = brightness == Brightness.dark;
  final seed = accent.seed;
  if (seed == null) {
    return _monochromeRoles(brightness, contrastLevel);
  }
  final source = Hct.fromInt(seed.toARGB32());
  final DynamicScheme s = switch (accent.style) {
    .tonalSpot => SchemeTonalSpot(
      sourceColorHct: source,
      isDark: isDark,
      contrastLevel: contrastLevel,
      specVersion: muiColorSpec,
    ),
    .neutral => SchemeNeutral(
      sourceColorHct: source,
      isDark: isDark,
      contrastLevel: contrastLevel,
      specVersion: muiColorSpec,
    ),
    .vibrant => SchemeVibrant(
      sourceColorHct: source,
      isDark: isDark,
      contrastLevel: contrastLevel,
      specVersion: muiColorSpec,
    ),
    .expressive => SchemeExpressive(
      sourceColorHct: source,
      isDark: isDark,
      contrastLevel: contrastLevel,
      specVersion: muiColorSpec,
    ),
  };
  final scheme = _toColorScheme(s, brightness);
  return (
    scheme: scheme,
    dim: MuiDimColors(
      primary: Color(s.primaryDim ?? s.primary),
      secondary: Color(s.secondaryDim ?? s.secondary),
      tertiary: Color(s.tertiaryDim ?? s.tertiary),
      error: Color(s.errorDim ?? s.error),
    ),
    status: _statusFamilies(scheme, s.errorPalette.chroma),
  );
}

Map<MuiStatus, MuiStatusColors> _statusFamilies(
  MuiColors scheme,
  double chroma,
) => {
  for (final status in MuiStatus.values)
    status: _statusOf(scheme, chroma, status),
};

/// Takes the error family's tones so each status keeps error's contrast.
MuiStatusColors _statusOf(MuiColors scheme, double chroma, MuiStatus status) {
  final hue = Hct.fromInt(scheme.harmonize(status.hueSource).toARGB32()).hue;
  final palette = TonalPalette.fromHueAndChroma(hue, chroma);
  Color at(Color errorRole) =>
      Color(palette.getHct(Hct.fromInt(errorRole.toARGB32()).tone).toInt());
  return MuiStatusColors(
    color: at(scheme.error),
    onColor: at(scheme.onError),
    container: at(scheme.errorContainer),
    onContainer: at(scheme.onErrorContainer),
  );
}

MuiColors _toColorScheme(DynamicScheme s, Brightness brightness) {
  final primary = Color(s.primary);
  return MuiColors(
    brightness: brightness,

    primary: primary,
    onPrimary: Color(s.onPrimary),
    primaryContainer: Color(s.primaryContainer),
    onPrimaryContainer: Color(s.onPrimaryContainer),
    primaryFixed: Color(s.primaryFixed),
    primaryFixedDim: Color(s.primaryFixedDim),
    onPrimaryFixed: Color(s.onPrimaryFixed),
    onPrimaryFixedVariant: Color(s.onPrimaryFixedVariant),

    secondary: Color(s.secondary),
    onSecondary: Color(s.onSecondary),
    secondaryContainer: Color(s.secondaryContainer),
    onSecondaryContainer: Color(s.onSecondaryContainer),
    secondaryFixed: Color(s.secondaryFixed),
    secondaryFixedDim: Color(s.secondaryFixedDim),
    onSecondaryFixed: Color(s.onSecondaryFixed),
    onSecondaryFixedVariant: Color(s.onSecondaryFixedVariant),

    tertiary: Color(s.tertiary),
    onTertiary: Color(s.onTertiary),
    tertiaryContainer: Color(s.tertiaryContainer),
    onTertiaryContainer: Color(s.onTertiaryContainer),
    tertiaryFixed: Color(s.tertiaryFixed),
    tertiaryFixedDim: Color(s.tertiaryFixedDim),
    onTertiaryFixed: Color(s.onTertiaryFixed),
    onTertiaryFixedVariant: Color(s.onTertiaryFixedVariant),

    error: Color(s.error),
    onError: Color(s.onError),
    errorContainer: Color(s.errorContainer),
    onErrorContainer: Color(s.onErrorContainer),

    surface: Color(s.surface),
    onSurface: Color(s.onSurface),
    surfaceDim: Color(s.surfaceDim),
    surfaceBright: Color(s.surfaceBright),
    surfaceContainerLowest: Color(s.surfaceContainerLowest),
    surfaceContainerLow: Color(s.surfaceContainerLow),
    surfaceContainer: Color(s.surfaceContainer),
    surfaceContainerHigh: Color(s.surfaceContainerHigh),
    surfaceContainerHighest: Color(s.surfaceContainerHighest),
    onSurfaceVariant: Color(s.onSurfaceVariant),

    outline: Color(s.outline),
    outlineVariant: Color(s.outlineVariant),

    inverseSurface: Color(s.inverseSurface),
    onInverseSurface: Color(s.inverseOnSurface),
    inversePrimary: Color(s.inversePrimary),

    shadow: Color(s.shadow),
    scrim: Color(s.scrim),
    surfaceTint: primary,
  );
}

/// The neutral accent: Monochrome, which only exists in the 2021 spec. Its
/// *Dim roles are null there, so they are read from its own palettes at
/// tones that keep the spec's rules (5+ tones apart, 4.5:1 on
/// surfaceContainerHigh).
MuiColorRoles _monochromeRoles(Brightness brightness, double contrastLevel) {
  final dark = brightness == Brightness.dark;
  final s = SchemeMonochrome(
    sourceColorHct: Hct.fromInt(0xFF000000),
    isDark: dark,
    contrastLevel: contrastLevel,
  );
  Color dim(TonalPalette palette, int light, int darkTone) =>
      Color(palette.tone(dark ? darkTone : light));
  final scheme = _toColorScheme(s, brightness);
  return (
    scheme: scheme,
    dim: MuiDimColors(
      primary: dim(s.primaryPalette, 20, 85),
      secondary: dim(s.secondaryPalette, 33, 72),
      tertiary: dim(s.tertiaryPalette, 33, 80),
      error: dim(s.errorPalette, 33, 72),
    ),
    status: _statusFamilies(scheme, s.errorPalette.chroma),
  );
}
