import 'dart:math';
import 'dart:ui';
import 'package:image/image.dart' as img;

class AiAnalysis {
  final Color dominantColor;
  final Color averageColor;
  final List<Color> palette;
  final double contrast;

  const AiAnalysis({
    required this.dominantColor,
    required this.averageColor,
    required this.palette,
    required this.contrast,
  });
}

class SkinAi {
  static AiAnalysis analyze(img.Image reference) {
    final histogram = <int, int>{};
    int totalR = 0, totalG = 0, totalB = 0, count = 0;
    int minLum = 255, maxLum = 0;

    for (final pixel in reference) {
      final r = pixel.r.toInt(), g = pixel.g.toInt(), b = pixel.b.toInt(), a = pixel.a.toInt();
      if (a < 128) continue;

      final key = (r << 16) | (g << 8) | b;
      histogram[key] = (histogram[key] ?? 0) + 1;
      totalR += r; totalG += g; totalB += b; count++;

      final lum = (r * 299 + g * 587 + b * 114) ~/ 1000;
      if (lum < minLum) minLum = lum;
      if (lum > maxLum) maxLum = lum;
    }

    if (count == 0) {
      return const AiAnalysis(
        dominantColor: Color(0xFF808080), averageColor: Color(0xFF808080),
        palette: [], contrast: 0.0,
      );
    }

    final sorted = histogram.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final palette = sorted.take(5).map((e) => Color(0xFF000000 | e.key)).toList();

    return AiAnalysis(
      dominantColor: palette.first,
      averageColor: Color.fromARGB(255, totalR ~/ count, totalG ~/ count, totalB ~/ count),
      palette: palette,
      contrast: (maxLum - minLum) / 255.0,
    );
  }

  static List<List<Color?>> generate({required AiAnalysis analysis, required int width, required int height, int seed = 0}) {
    final rng = Random(seed);
    final pixels = List.generate(height, (_) => List<Color?>.filled(width, null));
    final palette = analysis.palette;
    if (palette.isEmpty) return pixels;

    final baseColor = analysis.dominantColor;
    final shadowColor = _darken(baseColor, 0.6);
    final highlightColor = _lighten(baseColor, 1.2);
    final accentColor = palette.length > 1 ? palette[1] : highlightColor;

    _fillRegion(pixels, 0, 0, 7, 7, (x, y) => _lerpColor(highlightColor, shadowColor, y / 7.0));
    _fillRegion(pixels, 16, 16, 39, 31, (x, y) => _mixColor(baseColor, accentColor, 0.2 + rng.nextDouble() * 0.15));
    
    for (final region in [(40, 16, 47, 31), (32, 48, 39, 63)]) {
      _fillRegion(pixels, region.$1, region.$2, region.$3, region.$4, 
        (x, y) => _lerpColor(baseColor, shadowColor, ((y - region.$2) / (region.$4 - region.$2)) * 0.7));
    }

    for (final region in [(0, 16, 15, 31), (16, 48, 31, 63)]) {
      _fillRegion(pixels, region.$1, region.$2, region.$3, region.$4, 
        (x, y) => _lerpColor(_darken(baseColor, 0.85), shadowColor, (y - region.$2) / (region.$4 - region.$2)));
    }

    _fillRegion(pixels, 16, 32, 39, 47, (x, y) => rng.nextDouble() < 0.3 ? accentColor : null);

    return pixels;
  }

  static void _fillRegion(List<List<Color?>> pixels, int x1, int y1, int x2, int y2, Color? Function(int x, int y) colorFn) {
    for (int y = y1; y <= y2 && y < pixels.length; y++) {
      for (int x = x1; x <= x2 && x < pixels[y].length; x++) {
        pixels[y][x] = colorFn(x, y);
      }
    }
  }

  static Color _darken(Color c, double f) => Color.fromARGB(c.alpha, (c.red * f).toInt().clamp(0, 255), (c.green * f).toInt().clamp(0, 255), (c.blue * f).toInt().clamp(0, 255));
  static Color _lighten(Color c, double f) => Color.fromARGB(c.alpha, (c.red * f).toInt().clamp(0, 255), (c.green * f).toInt().clamp(0, 255), (c.blue * f).toInt().clamp(0, 255));
  static Color _lerpColor(Color a, Color b, double t) {
    t = t.clamp(0.0, 1.0);
    return Color.fromARGB(255, (a.red + (b.red - a.red) * t).toInt(), (a.green + (b.green - a.green) * t).toInt(), (a.blue + (b.blue - a.blue) * t).toInt());
  }
  static Color _mixColor(Color a, Color b, double t) => _lerpColor(a, b, t);
}