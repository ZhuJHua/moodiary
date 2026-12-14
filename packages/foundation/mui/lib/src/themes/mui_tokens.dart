import 'package:flutter/widgets.dart';
import 'package:mui/src/themes/density.dart';
import 'package:mui/src/themes/tokens.dart';
import 'package:mui/src/themes/typography.dart';
import 'package:mui/src/themes/value.dart';

@immutable
class MuiTokens with MuiValue {
  const MuiTokens({
    required this.font,
    required this.radii,
    this.density = const MuiDensity.touch(),
    required this.spacing,
    required this.motion,
    required this.borders,
    required this.elevations,
    required this.states,
  });

  final MuiFontConfig font;
  final MuiRadii radii;
  final MuiDensity density;
  final MuiSpacing spacing;
  final MuiMotion motion;
  final MuiBorders borders;
  final MuiElevations elevations;
  final MuiStateTokens states;

  double containerRadius(MuiContainer role) =>
      (radii.lg * role.factor * density.containerScale).roundToDouble();

  BorderRadius containerBorderRadius(MuiContainer role) =>
      BorderRadius.circular(containerRadius(role));

  BorderRadius innerRadius(MuiContainer role, double inset) =>
      MuiRadius.inside(containerBorderRadius(role), inset);

  @override
  List<Object?> get props => [
    font,
    radii,
    density,
    spacing,
    motion,
    borders,
    elevations,
    states,
  ];

  MuiTokens copyWith({
    MuiFontConfig? font,
    MuiRadii? radii,
    MuiDensity? density,
    MuiSpacing? spacing,
    MuiMotion? motion,
    MuiBorders? borders,
    MuiElevations? elevations,
    MuiStateTokens? states,
  }) => MuiTokens(
    font: font ?? this.font,
    radii: radii ?? this.radii,
    density: density ?? this.density,
    spacing: spacing ?? this.spacing,
    motion: motion ?? this.motion,
    borders: borders ?? this.borders,
    elevations: elevations ?? this.elevations,
    states: states ?? this.states,
  );

  MuiTokens lerp(MuiTokens other, double t) {
    if (this == other || t == 1) return other;
    if (t == 0) return this;
    final second = t < 0.5 ? this : other;
    return MuiTokens(
      font: MuiFontConfig.lerp(font, other.font, t),
      radii: radii == other.radii
          ? other.radii
          : MuiRadii.lerp(radii, other.radii, t),
      density: second.density,
      spacing: second.spacing,
      motion: second.motion,
      borders: second.borders,
      elevations: elevations == other.elevations
          ? other.elevations
          : MuiElevations.lerp(elevations, other.elevations, t),
      states: second.states,
    );
  }

  factory MuiTokens.fallback(Brightness brightness) {
    return MuiTokens(
      font: const MuiFontConfig(),
      radii: const MuiRadii(),
      spacing: const MuiSpacing(),
      motion: const MuiMotion(),
      borders: const MuiBorders(),
      elevations: MuiElevations.of(brightness),
      states: MuiStateTokens.of(brightness),
    );
  }
}
