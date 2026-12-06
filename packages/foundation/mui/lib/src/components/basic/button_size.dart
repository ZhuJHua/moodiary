import 'package:mui/mui.dart';

enum MButtonSize {
  small,

  medium,

  large;

  static const sm = small, md = medium, lg = large;

  double get height => heightFor(const MuiDensity.touch());

  double heightFor(MuiDensity density) => switch (this) {
    MButtonSize.small => density.controlSm,
    MButtonSize.medium => density.controlMd,
    MButtonSize.large => density.controlLg,
  };

  double get horizontalPadding => switch (this) {
    MButtonSize.small => 12,
    MButtonSize.medium => 16,
    MButtonSize.large => 24,
  };

  double radius(MuiRadii radii) => MuiRadius.forHeight(height);

  double paddingFor(MuiDensity density) => density.mode == MuiInputMode.touch
      ? horizontalPadding
      : switch (this) {
          small => 8,
          medium => 12,
          large => 16,
        };
}
