import 'package:flutter/foundation.dart';
import 'package:mui/src/themes/tokens.dart';
import 'package:mui/src/themes/value.dart';

enum MuiInputMode { touch, pointer }

@immutable
class MuiDensity with MuiValue {
  const MuiDensity.touch()
    : mode = MuiInputMode.touch,
      controlSm = 32,
      controlMd = 40,
      controlLg = 56,
      hitTarget = 48,
      fieldMin = 48,
      rowOneLineMin = 56,
      rowTwoLineMin = 72,
      menuItemMin = 40,
      icon = 20,
      containerScale = 1,
      scrollbarThickness = 4;

  const MuiDensity.pointer()
    : mode = MuiInputMode.pointer,
      controlSm = 24,
      controlMd = 32,
      controlLg = 40,
      hitTarget = 24,
      fieldMin = 32,
      rowOneLineMin = 40,
      rowTwoLineMin = 56,
      menuItemMin = 32,
      icon = 16,
      containerScale = 0.5,
      scrollbarThickness = 8;

  final MuiInputMode mode;
  final double controlSm;
  final double controlMd;
  final double controlLg;
  final double hitTarget;
  final double fieldMin;
  final double rowOneLineMin;
  final double rowTwoLineMin;
  final double menuItemMin;
  final double icon;
  final double containerScale;
  final double scrollbarThickness;

  double controlRadiusFor(double height) => MuiRadius.forHeight(height);
  double get controlRadius => controlRadiusFor(controlMd);

  @override
  List<Object?> get props => [
    mode,
    controlSm,
    controlMd,
    controlLg,
    hitTarget,
    fieldMin,
    rowOneLineMin,
    rowTwoLineMin,
    menuItemMin,
    icon,
    containerScale,
    scrollbarThickness,
  ];
}
