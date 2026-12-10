import 'package:mui/src/themes/color/accent_scale.dart';
import 'package:mui/src/themes/color/radix_scales.dart';

// Radix sRGB templates. Grass is reserved for success states.
const _templates = [
  radixRed,
  radixOrange,
  radixAmber,
  radixYellow,
  radixGreen,
  radixTeal,
  radixBlue,
  radixIndigo,
  radixViolet,
];

AccentGenerator _generator(bool dark) => AccentGenerator(dark, [
  for (final scale in _templates)
    (dark ? scale.dark : scale.light).solid.map((color) => color.toARGB32()),
]);

final _light = _generator(false);
final _dark = _generator(true);

AccentGenerator radixAccent(bool dark) => dark ? _dark : _light;
