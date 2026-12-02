import 'package:material_ui/material_ui.dart';
import 'package:mui/src/themes/color_scheme.dart';
import 'package:mui/src/themes/density.dart';
import 'package:mui/src/themes/tokens.dart';
import 'package:mui/src/themes/typography.dart';
import 'package:mui/src/themes/value.dart';

@immutable
class MuiTokens extends ThemeExtension<MuiTokens> with MuiValue {
  const MuiTokens({
    required this.onMedia,
    required this.dim,
    required this.success,
    required this.info,
    required this.warning,
    required this.font,
    required this.radii,
    this.density = const MuiDensity.touch(),
    required this.spacing,
    required this.motion,
    required this.borders,
    required this.elevations,
    required this.states,
  });

  final Color onMedia;

  final MuiDimColors dim;

  final MuiStatusColors success;
  final MuiStatusColors info;
  final MuiStatusColors warning;

  MuiStatusColors status(MuiStatus status) => switch (status) {
    .info => info,
    .success => success,
    .warning => warning,
  };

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

  @override
  List<Object?> get props => [
    onMedia,
    dim,
    success,
    info,
    warning,
    font,
    radii,
    density,
    spacing,
    motion,
    borders,
    elevations,
    states,
  ];

  @override
  MuiTokens copyWith({
    Color? onMedia,
    MuiDimColors? dim,
    MuiStatusColors? success,
    MuiStatusColors? info,
    MuiStatusColors? warning,
    MuiFontConfig? font,
    MuiRadii? radii,
    MuiDensity? density,
    MuiSpacing? spacing,
    MuiMotion? motion,
    MuiBorders? borders,
    MuiElevations? elevations,
    MuiStateTokens? states,
  }) => MuiTokens(
    onMedia: onMedia ?? this.onMedia,
    dim: dim ?? this.dim,
    success: success ?? this.success,
    info: info ?? this.info,
    warning: warning ?? this.warning,
    font: font ?? this.font,
    radii: radii ?? this.radii,
    density: density ?? this.density,
    spacing: spacing ?? this.spacing,
    motion: motion ?? this.motion,
    borders: borders ?? this.borders,
    elevations: elevations ?? this.elevations,
    states: states ?? this.states,
  );

  @override
  MuiTokens lerp(ThemeExtension<MuiTokens>? other, double t) {
    if (other is! MuiTokens) return this;
    final second = t < 0.5 ? this : other;
    return MuiTokens(
      onMedia: Color.lerp(onMedia, other.onMedia, t)!,
      dim: MuiDimColors.lerp(dim, other.dim, t),
      success: MuiStatusColors.lerp(success, other.success, t),
      info: MuiStatusColors.lerp(info, other.info, t),
      warning: MuiStatusColors.lerp(warning, other.warning, t),
      font: second.font,
      radii: second.radii,
      density: second.density,
      spacing: second.spacing,
      motion: second.motion,
      borders: second.borders,
      elevations: MuiElevations.lerp(elevations, other.elevations, t),
      states: second.states,
    );
  }

  factory MuiTokens.fallback(Brightness brightness) {
    final roles = resolveColorRoles(brightness, const MuiAccent.neutral());
    final status = roles.status;
    return MuiTokens(
      onMedia: const Color(0xFFFFFFFF),
      dim: roles.dim,
      success: status[MuiStatus.success]!,
      info: status[MuiStatus.info]!,
      warning: status[MuiStatus.warning]!,
      font: const MuiFontConfig(),
      radii: const MuiRadii(),
      spacing: const MuiSpacing(),
      motion: const MuiMotion(),
      borders: const MuiBorders(),
      elevations: MuiElevations.of(brightness),
      states: const MuiStateTokens(),
    );
  }
}
