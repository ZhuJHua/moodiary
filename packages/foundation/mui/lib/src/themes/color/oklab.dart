import 'dart:math' as math;

// Björn Ottosson's D65 sRGB ↔ OKLab matrices. L is on the 0–1 scale.
final _linear = List<double>.generate(256, (byte) {
  final v = byte / 255;
  return v <= .04045 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
});

double _cubeRoot(double x) => math.pow(x, 1 / 3).toDouble();

class OkLab {
  const OkLab(this.l, this.a, this.b);
  factory OkLab.fromArgb(int argb) {
    final r = _linear[(argb >> 16) & 255];
    final g = _linear[(argb >> 8) & 255];
    final b = _linear[argb & 255];
    final x = _cubeRoot(.4122214708 * r + .5363325363 * g + .0514459929 * b);
    final y = _cubeRoot(.2119034982 * r + .6806995451 * g + .1073969566 * b);
    final z = _cubeRoot(.0883024619 * r + .2817188376 * g + .6299787005 * b);
    return OkLab(
      .2104542553 * x + .793617785 * y - .0040720468 * z,
      1.9779984951 * x - 2.428592205 * y + .4505937099 * z,
      .0259040371 * x + .7827717662 * y - .808675766 * z,
    );
  }
  final double l, a, b;
  OkLch get lch => OkLch(l, math.sqrt(a * a + b * b), math.atan2(b, a));
  double deltaE(OkLab other) {
    final dl = l - other.l, da = a - other.a, db = b - other.b;
    return math.sqrt(dl * dl + da * da + db * db);
  }

  OkLab mix(OkLab other, double t) => OkLab(
    l + (other.l - l) * t,
    a + (other.a - a) * t,
    b + (other.b - b) * t,
  );
}

typedef _Rgb = ({double r, double g, double b});

class OkLch {
  const OkLch(this.l, this.c, this.h);
  final double l, c, h; // Hue in radians.
  OkLab get lab => OkLab(l, c * math.cos(h), c * math.sin(h));
  OkLch withLightness(double value) => OkLch(value, c, h);

  int toArgb() {
    final lightness = l.clamp(0.0, 1.0);
    final cosH = math.cos(h), sinH = math.sin(h);
    _Rgb channels(double chroma) {
      final a = chroma * cosH, b = chroma * sinH;
      final x = lightness + .3963377774 * a + .2158037573 * b;
      final y = lightness - .1055613458 * a - .0638541728 * b;
      final z = lightness - .0894841775 * a - 1.291485548 * b;
      final xx = x * x * x, yy = y * y * y, zz = z * z * z;
      return (
        r: 4.0767416621 * xx - 3.3077115913 * yy + .2309699292 * zz,
        g: -1.2684380046 * xx + 2.6097574011 * yy - .3413193965 * zz,
        b: -.0041960863 * xx - .7034186147 * yy + 1.707614701 * zz,
      );
    }

    // Tolerate matrix roundoff at a primary before quantizing to 8-bit sRGB.
    bool inside(double v) => v >= -1e-7 && v <= 1.0000001;
    bool inGamut(_Rgb rgb) => inside(rgb.r) && inside(rgb.g) && inside(rgb.b);
    var rgb = channels(c);
    if (!inGamut(rgb)) {
      var low = 0.0, high = c;
      rgb = channels(low);
      for (var i = 0; i < 20; i++) {
        final mid = (low + high) / 2;
        final candidate = channels(mid);
        if (inGamut(candidate)) {
          low = mid;
          rgb = candidate;
        } else {
          high = mid;
        }
      }
    }
    int byte(double v) {
      final encoded = v <= .0031308
          ? 12.92 * v
          : 1.055 * math.pow(v, 1 / 2.4) - .055;
      return (encoded * 255).round().clamp(0, 255);
    }

    return 0xFF000000 | (byte(rgb.r) << 16) | (byte(rgb.g) << 8) | byte(rgb.b);
  }
}

double _luminance(int argb) =>
    .2126 * _linear[(argb >> 16) & 255] +
    .7152 * _linear[(argb >> 8) & 255] +
    .0722 * _linear[argb & 255];

/// WCAG 2 relative luminance contrast of opaque, quantized sRGB colors.
double contrastRatio(int a, int b) {
  final x = _luminance(a) + .05, y = _luminance(b) + .05;
  return x >= y ? x / y : y / x;
}
