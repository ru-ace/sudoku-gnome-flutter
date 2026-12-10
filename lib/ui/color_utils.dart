import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Перевод OKLab/OKLch в sRGB. Формулы из CSS Color 4; используются, чтобы
/// повторить палитру `origin/data/style.css` без зависимости от GTK.
Color colorFromOklab(double l, double a, double b) {
  final l_ = l + 0.3963377774 * a + 0.2158037573 * b;
  final m_ = l - 0.1055613458 * a - 0.0638541728 * b;
  final s_ = l - 0.0894841775 * a - 1.2914855480 * b;

  final lc = l_ * l_ * l_;
  final mc = m_ * m_ * m_;
  final sc = s_ * s_ * s_;

  final r = 4.0767416621 * lc - 3.3077115913 * mc + 0.2309699292 * sc;
  final g = -1.2684380046 * lc + 2.6097574011 * mc - 0.3413193965 * sc;
  final bl = -0.0041960863 * lc - 0.7034186147 * mc + 1.7076147010 * sc;

  return Color.fromARGB(255, _gamma(r), _gamma(g), _gamma(bl));
}

/// OKLch с углом в градусах (как в CSS `oklch(L C H)`).
Color oklch(double l, double c, double h) {
  final radians = h * math.pi / 180.0;
  return colorFromOklab(l, c * math.cos(radians), c * math.sin(radians));
}

/// Обратный перевод: sRGB → OKLab. Нужен для `oklab(from accent L a b)`.
({double l, double a, double b}) oklabFromColor(Color color) {
  double linear(int channel) {
    final value = channel / 255.0;
    return value <= 0.04045
        ? value / 12.92
        : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = linear((color.r * 255.0).round());
  final g = linear((color.g * 255.0).round());
  final b = linear((color.b * 255.0).round());

  final l = math
      .pow(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b, 1 / 3)
      .toDouble();
  final m = math
      .pow(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b, 1 / 3)
      .toDouble();
  final s = math
      .pow(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b, 1 / 3)
      .toDouble();

  return (
    l: 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    a: 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    b: 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  );
}

/// CSS `oklab(from var(--accent) 0.5 a b)` — тот же оттенок, другая светлота.
Color oklabWithLightness(Color base, double lightness) {
  final lab = oklabFromColor(base);
  return colorFromOklab(lightness, lab.a, lab.b);
}

int _gamma(double value) {
  final clamped = value.clamp(0.0, 1.0);
  final encoded = clamped <= 0.0031308
      ? 12.92 * clamped
      : 1.055 * math.pow(clamped, 1 / 2.4).toDouble() - 0.055;
  return (encoded * 255).round().clamp(0, 255);
}
