import 'dart:math' as math;

// Linear light for each 8-bit sRGB channel value.
final _linear = List<double>.generate(256, (byte) {
  final v = byte / 255;
  return v <= .04045 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
});

double _luminance(int argb) =>
    .2126 * _linear[(argb >> 16) & 255] +
    .7152 * _linear[(argb >> 8) & 255] +
    .0722 * _linear[argb & 255];

/// WCAG 2 relative luminance contrast of opaque, quantized sRGB colors.
double contrastRatio(int a, int b) {
  final x = _luminance(a) + .05, y = _luminance(b) + .05;
  return x >= y ? x / y : y / x;
}
