import 'dart:ui';
import 'palette.dart';

class SkinBuffers {
  final List<List<Color?>> base;
  final List<List<Color?>> overlay;
  SkinBuffers(this.base, this.overlay);
}

/// Детерминированные шаблоны скинов (vanilla 64×64 UV).
class SkinTemplates {
  static SkinBuffers nekoGirl() {
    final base = List.generate(64, (_) => List<Color?>.filled(64, null));
    final overlay = List.generate(64, (_) => List<Color?>.from(List.filled(64, null)));

    final k = SkinPalette.defaults['K']!; // чёрный
    final p = SkinPalette.defaults['P']!; // тёмно-сливовый (волосы)
    final m = SkinPalette.defaults['M']!; // бордовый (пряди)
    final b = SkinPalette.defaults['B']!; // багровый (акценты)
    final s = SkinPalette.defaults['S']!; // кожа
    final w = SkinPalette.defaults['W']!; // белый
    final r = SkinPalette.defaults['R']!; // красный (глаза)
    final d = SkinPalette.defaults['D']!; // тень красного
    final h = SkinPalette.defaults['H']!; // румянец

    void fill(List<List<Color?>> c, int x, int y, int ww, int hh, Color col) {
      for (int yy = y; yy < y + hh && yy < 64; yy++) {
        for (int xx = x; xx < x + ww && xx < 64; xx++) {
          c[yy][xx] = col;
        }
      }
    }

    void px(List<List<Color?>> c, int x, int y, Color col) {
      if (x >= 0 && x < 64 && y >= 0 && y < 64) c[y][x] = col;
    }

    void xMark(List<List<Color?>> c, int x, int y, Color col) {
      px(c, x, y, col); px(c, x + 1, y, col);
      px(c, x, y + 1, col); px(c, x + 1, y + 1, col);
      px(c, x, y, col); px(c, x + 1, y + 1, col);
    }

    // ── ГОЛОВА (front 8,8 | top 8,0 | bottom 16,0 | right 0,8 | left 16,8 | back 24,8)
    // Лицо: кожа + чёлка
    fill(base, 8, 8, 8, 8, s);
    fill(base, 8, 8, 8, 2, p);                 // чёлка
    fill(base, 8, 10, 1, 6, p);                // боковая прядь L
    fill(base, 15, 10, 1, 6, p);               // боковая прядь R
    px(base, 10, 9, m); px(base, 13, 9, m);    // блики чёлки
    px(base, 10, 11, r); px(base, 13, 11, r);  // красные глаза
    px(base, 10, 12, d); px(base, 13, 12, d);  // тень глаз
    px(base, 9, 12, h); px(base, 14, 12, h);   // румянец
    px(base, 11, 13, d); px(base, 12, 13, d);  // рот
    // X-заколки на чёлке (как на референсе: белая слева, красная справа)
    xMark(base, 8, 8, w);
    xMark(base, 14, 8, r);
    // Макушка / затылок / бока — волосы
    fill(base, 8, 0, 8, 8, p);
    fill(base, 10, 0, 1, 8, m); fill(base, 13, 0, 1, 8, m);
    fill(base, 16, 0, 8, 8, p);                // низ головы
    fill(base, 0, 8, 8, 8, p);                 // правая сторона
    fill(base, 2, 8, 1, 8, m);
    fill(base, 16, 8, 8, 8, p);                // левая сторона
    fill(base, 18, 8, 1, 8, m);
    fill(base, 24, 8, 8, 8, p);                // затылок
    fill(base, 26, 12, 1, 4, m); fill(base, 29, 12, 1, 4, m);
    // Overlay головы: длинные пряди у лица
    fill(overlay, 40, 9, 1, 6, m); fill(overlay, 45, 9, 1, 6, m);
    px(overlay, 41, 15, b); px(overlay, 44, 15, b);

    // ── ТОРС (front 20,20 | back 32,20 | sides 16,20/28,20 | top 20,16 | bottom 28,16)
    fill(base, 20, 20, 8, 12, k);              // чёрное худи
    fill(base, 20, 20, 8, 1, b);               // воротник
    fill(base, 23, 21, 2, 7, b);               // молния
    fill(base, 20, 31, 8, 1, d);               // подол
    // Спина: корона (как на референсе «Сзади»)
    fill(base, 32, 20, 8, 12, k);
    px(base, 34, 24, b); px(base, 36, 23, b); px(base, 38, 24, b);
    fill(base, 34, 25, 5, 2, b);
    px(base, 35, 27, d); px(base, 36, 27, d); px(base, 37, 27, d);
    fill(base, 16, 20, 4, 12, k); fill(base, 28, 20, 4, 12, k); // бока
    fill(base, 20, 16, 8, 4, k); fill(base, 28, 16, 8, 4, k);   // верх/низ
    // Overlay торса: красная оторочка + шнурки
    fill(overlay, 20, 36, 1, 12, b); fill(overlay, 27, 36, 1, 12, b);
    px(overlay, 23, 37, w); px(overlay, 24, 37, w);

    // ── ПРАВАЯ РУКА (front 44,20 | top 44,16 | bottom 48,16 | sides 40,20/48,20 | back 52,20)
    fill(base, 44, 20, 4, 12, k);
    fill(base, 44, 24, 4, 1, b);               // манжета-акцент
    fill(base, 44, 30, 4, 2, s);               // кисть
    fill(base, 40, 20, 4, 12, k); fill(base, 48, 20, 4, 12, k);
    fill(base, 52, 20, 4, 12, k);
    fill(base, 44, 16, 4, 4, k); fill(base, 48, 16, 4, 4, k);
    // ── ЛЕВАЯ РУКА (front 52,52 | top 52,48 | sides 48,52/56,52 | back 60,52)
    fill(base, 52, 52, 4, 12, k);
    fill(base, 52, 56, 4, 1, b);
    fill(base, 52, 62, 4, 2, s);
    fill(base, 48, 52, 4, 12, k); fill(base, 56, 52, 4, 12, k);
    fill(base, 60, 52, 4, 12, k);
    fill(base, 52, 48, 4, 4, k); fill(base, 56, 48, 4, 4, k);

    // ── ПРАВАЯ НОГА (front 4,20 | top 4,16 | bottom 8,16 | sides 0,20/8,20 | back 12,20)
    fill(base, 4, 20, 4, 4, k);                // юбка
    fill(base, 4, 24, 4, 2, s);                // полоса гольфа
    fill(base, 4, 26, 4, 2, k);
    fill(base, 4, 28, 4, 2, s);
    fill(base, 4, 30, 4, 1, k);                // обувь
    fill(base, 4, 31, 4, 1, w);                // подошва
    fill(base, 0, 20, 4, 12, k); fill(base, 8, 20, 4, 12, k);
    fill(base, 12, 20, 4, 12, k);
    fill(base, 4, 16, 4, 4, k); fill(base, 8, 16, 4, 4, k);
    // ── ЛЕВАЯ НОГА (front 20,52 | top 20,48 | sides 16,52/24,52 | back 28,52)
    fill(base, 20, 52, 4, 4, k);
    fill(base, 20, 56, 4, 2, s);
    fill(base, 20, 58, 4, 2, k);
    fill(base, 20, 60, 4, 2, s);
    fill(base, 20, 62, 4, 1, k);
    fill(base, 20, 63, 4, 1, w);
    fill(base, 16, 52, 4, 12, k); fill(base, 24, 52, 4, 12, k);
    fill(base, 28, 52, 4, 12, k);
    fill(base, 20, 48, 4, 4, k); fill(base, 24, 48, 4, 4, k);

    // ── 4D-текстуры в свободной зоне (0,48)-(15,63): уши + хвост
    // Ушко (треугольник)
    fill(base, 0, 50, 4, 2, p);
    fill(base, 1, 48, 2, 2, p);
    px(base, 1, 51, h); px(base, 2, 51, h);    // внутренняя розовая часть
    // Хвост: 3 сегмента с полосками
    fill(base, 4, 48, 3, 4, k);
    px(base, 4, 49, b); px(base, 5, 49, b);
    fill(base, 7, 48, 3, 4, k);
    px(base, 7, 50, b); px(base, 8, 50, b);
    fill(base, 10, 48, 3, 4, k);
    fill(base, 10, 51, 3, 1, b);

    return SkinBuffers(base, overlay);
  }
}