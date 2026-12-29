import 'dart:math';
import 'dart:ui';
import 'package:image/image.dart' as img;

class AiAnalysis {
  final Color skinTone;   // кожа лица/кистей
  final Color hair;       // волосы
  final Color clothing;   // основная одежда
  final Color accent;     // яркий акцент (глаза, молния, корона)
  final Color shadow;     // тень
  final List<Color> palette;
  final double contrast;

  const AiAnalysis({
    required this.skinTone,
    required this.hair,
    required this.clothing,
    required this.accent,
    required this.shadow,
    required this.palette,
    required this.contrast,
  });
}

class SkinAi {
  static double _lum(int r, int g, int b) => (r * 299 + g * 587 + b * 114) / 1000.0;
  static double _sat(int r, int g, int b) {
    final mx = max(r, max(g, b));
    final mn = min(r, min(g, b));
    return mx == 0 ? 0 : (mx - mn) / mx;
  }

  static AiAnalysis analyze(img.Image reference) {
    final bytes = reference.getBytes();
    final ch = reference.numChannels;
    final numPixels = reference.width * reference.height;

    final histogram = <int, int>{};
    int totalR = 0, totalG = 0, totalB = 0, count = 0;
    double minLum = 255, maxLum = 0;

    for (int i = 0; i < numPixels; i++) {
      final idx = i * ch;
      final r = bytes[idx];
      final g = ch > 1 ? bytes[idx + 1] : r;
      final b = ch > 2 ? bytes[idx + 2] : r;
      final a = ch == 4 ? bytes[idx + 3] : 255;
      if (a < 128) continue;

      final key = (r << 16) | (g << 8) | b;
      histogram[key] = (histogram[key] ?? 0) + 1;
      totalR += r; totalG += g; totalB += b; count++;

      final lum = _lum(r, g, b);
      if (lum < minLum) minLum = lum;
      if (lum > maxLum) maxLum = lum;
    }

    if (count == 0) {
      return AiAnalysis(
        skinTone: const Color(0xFFEED2D9), hair: const Color(0xFF1F0D17),
        clothing: const Color(0xFF0E0710), accent: const Color(0xFFC41E3A),
        shadow: const Color(0xFF6A0D1E), palette: const [], contrast: 0,
      );
    }

    final sorted = histogram.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Палитра топ-12 для семантического разбора
    final palette = sorted.take(12).map((e) => e.key).toList();

    // === СЕМАНТИЧЕСКИЙ РАЗБОР ===
    // Кожа: тёплый (r>g>b), светлый (lum 110..235), средняя насыщенность
    int? skin;
    for (final key in palette) {
      final r = (key >> 16) & 0xFF, g = (key >> 8) & 0xFF, b = key & 0xFF;
      final lum = _lum(r, g, b);
      if (r >= g && g >= b && lum > 110 && lum < 235 && _sat(r, g, b) < 0.55) {
        skin = key; break;
      }
    }
    skin ??= 0xFFEED2D9;

    // Волосы: тёмный, но НЕ почти-чёрный фон (lum 8..90)
    int? hair;
    for (final key in palette) {
      final r = (key >> 16) & 0xFF, g = (key >> 8) & 0xFF, b = key & 0xFF;
      final lum = _lum(r, g, b);
      if (lum >= 8 && lum <= 90 && key != skin) { hair = key; break; }
    }
    hair ??= 0xFF1F0D17;

    // Одежда: доминант ИСКЛЮЧАЯ почти-чёрный фон (lum < 15)
    int? clothing;
    for (final e in sorted) {
      final key = e.key;
      final r = (key >> 16) & 0xFF, g = (key >> 8) & 0xFF, b = key & 0xFF;
      if (_lum(r, g, b) < 15) continue;
      if (key == skin || key == hair) continue;
      clothing = key; break;
    }
    clothing ??= 0xFF0E0710;

    // Акцент: самый насыщенный (sat > 0.45), lum > 50
    int? accent;
    double bestSat = 0.45;
    for (final key in palette) {
      final r = (key >> 16) & 0xFF, g = (key >> 8) & 0xFF, b = key & 0xFF;
      final s = _sat(r, g, b);
      if (s > bestSat && _lum(r, g, b) > 50) { bestSat = s; accent = key; }
    }
    accent ??= 0xFFC41E3A;

    // Тень: темнее одежды
    final cr = (clothing >> 16) & 0xFF, cg = (clothing >> 8) & 0xFF, cb = clothing & 0xFF;
    final shadow = ((max(0, cr - 60) << 16) | (max(0, cg - 60) << 8) | max(0, cb - 60));

    return AiAnalysis(
      skinTone: Color(0xFF000000 | skin),
      hair: Color(0xFF000000 | hair),
      clothing: Color(0xFF000000 | clothing),
      accent: Color(0xFF000000 | accent),
      shadow: Color(0xFF000000 | shadow),
      palette: palette.map((k) => Color(0xFF000000 | k)).toList(),
      contrast: (maxLum - minLum) / 255.0,
    );
  }

  static List<List<Color?>> generate({
    required AiAnalysis a,
    required int width,
    required int height,
    int seed = 0,
  }) {
    final rng = Random(seed);
    final px = List.generate(height, (_) => List<Color?>.filled(width, null));

    void fill(int x1, int y1, int x2, int y2, Color? Function(int x, int y) f) {
      for (int y = y1; y <= y2 && y < height; y++) {
        for (int x = x1; x <= x2 && x < width; x++) {
          px[y][x] = f(x, y);
        }
      }
    }

    // === ГОЛОВА (front 8,8-15,15) ===
    fill(8, 8, 15, 15, (x, y) {
      if (y <= 10) return a.hair;                    // чёлка
      if (x == 8 || x == 15) return a.hair;          // боковые пряди
      if ((x == 10 || x == 13) && y == 11) return a.accent; // глаза
      if ((x == 10 || x == 13) && y == 12) return a.shadow; // тень глаза
      if ((x == 9 || x == 14) && y == 12) return _mix(a.skinTone, a.accent, 0.35); // румянец
      return a.skinTone;
    });
    // Макушка/затылок/бока — волосы
    fill(8, 0, 15, 7, (x, y) => a.hair);
    fill(16, 0, 23, 7, (x, y) => a.hair);
    fill(0, 8, 7, 15, (x, y) => a.hair);
    fill(16, 8, 23, 15, (x, y) => a.hair);
    fill(24, 8, 31, 15, (x, y) => a.hair);

    // === ТОРС (front 20,20-27,31) ===
    fill(20, 20, 27, 31, (x, y) {
      if (y == 20) return a.accent;                  // воротник
      if (x == 23 || x == 24) return a.accent;       // молния
      if (y == 31) return a.shadow;                  // подол
      return a.clothing;
    });
    fill(32, 20, 39, 31, (x, y) {                    // спина + «корона» акцентом
      if (x >= 34 && x <= 38 && y >= 24 && y <= 26 && ((x + y) % 3 != 0)) return a.accent;
      return a.clothing;
    });
    fill(16, 20, 19, 31, (x, y) => a.clothing);
    fill(28, 20, 31, 31, (x, y) => a.clothing);
    fill(20, 16, 27, 19, (x, y) => a.clothing);
    fill(28, 16, 35, 19, (x, y) => a.clothing);

    // === РУКИ (правая 40-55, левая 48-63 в зоне 48+) ===
    fill(44, 20, 47, 31, (x, y) {
      if (y >= 30) return a.skinTone;                // кисть
      if (y == 24) return a.accent;                  // манжета
      return a.clothing;
    });
    fill(40, 20, 43, 31, (x, y) => a.clothing);
    fill(48, 20, 51, 31, (x, y) => a.clothing);
    fill(52, 20, 55, 31, (x, y) => a.clothing);
    fill(44, 16, 47, 19, (x, y) => a.clothing);
    fill(48, 16, 51, 19, (x, y) => a.clothing);

    fill(52, 52, 55, 63, (x, y) {
      if (y >= 62) return a.skinTone;
      if (y == 56) return a.accent;
      return a.clothing;
    });
    fill(48, 52, 51, 63, (x, y) => a.clothing);
    fill(56, 52, 59, 63, (x, y) => a.clothing);
    fill(60, 52, 63, 63, (x, y) => a.clothing);
    fill(52, 48, 55, 51, (x, y) => a.clothing);
    fill(56, 48, 59, 51, (x, y) => a.clothing);

    // === НОГИ (правая 0-15, левая 16-31 в зоне 48+) ===
    // «гольфы»: одежда + полоса кожи
    fill(4, 20, 7, 31, (x, y) {
      if (y >= 24 && y <= 25) return a.skinTone;
      if (y >= 28 && y <= 29) return a.skinTone;
      if (y == 31) return const Color(0xFFFAF3F7);   // подошва
      return a.clothing;
    });
    fill(0, 20, 3, 31, (x, y) => a.clothing);
    fill(8, 20, 11, 31, (x, y) => a.clothing);
    fill(12, 20, 15, 31, (x, y) => a.clothing);
    fill(4, 16, 7, 19, (x, y) => a.clothing);
    fill(8, 16, 11, 19, (x, y) => a.clothing);

    fill(20, 52, 23, 63, (x, y) {
      if (y >= 56 && y <= 57) return a.skinTone;
      if (y >= 60 && y <= 61) return a.skinTone;
      if (y == 63) return const Color(0xFFFAF3F7);
      return a.clothing;
    });
    fill(16, 52, 19, 63, (x, y) => a.clothing);
    fill(24, 52, 27, 63, (x, y) => a.clothing);
    fill(28, 52, 31, 63, (x, y) => a.clothing);
    fill(20, 48, 23, 51, (x, y) => a.clothing);
    fill(24, 48, 27, 51, (x, y) => a.clothing);

    // === OVERLAY-зона головы (32,0-39,7): длинные пряди ===
    // (overlay рисуется отдельным слоем — вернём его как base-акцент в зоне 40,8)
    // Здесь оставляем overlay чистым; пряди уже в base.

    // Случайные «пиксели-шум» для пиксель-арт живости (только на торсе)
    for (int i = 0; i < 14; i++) {
      final x = 20 + rng.nextInt(8);
      final y = 21 + rng.nextInt(10);
      px[y][x] = _mix(a.clothing, a.shadow, 0.5);
    }

    return px;
  }

  static Color _mix(Color a, Color b, double t) {
    t = t.clamp(0.0, 1.0);
    return Color.fromARGB(255,
      (a.red + (b.red - a.red) * t).toInt(),
      (a.green + (b.green - a.green) * t).toInt(),
      (a.blue + (b.blue - a.blue) * t).toInt(),
    );
  }
}