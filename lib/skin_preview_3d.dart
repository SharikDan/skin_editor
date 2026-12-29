import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

/// 3D-превью скина Minecraft (vanilla layout 64×64).
/// Рендер через CustomPainter без внешних 3D-библиотек.
class SkinPreview3D extends StatefulWidget {
  final List<List<Color?>> base;
  final List<List<Color?>> overlay;

  const SkinPreview3D({
    super.key,
    required this.base,
    required this.overlay,
  });

  @override
  State<SkinPreview3D> createState() => _SkinPreview3DState();
}

class _SkinPreview3DState extends State<SkinPreview3D>
    with SingleTickerProviderStateMixin {
  double _rotationY = -math.pi / 6; // начальный поворот по Y
  double _rotationX = math.pi / 12; // лёгкий наклон сверху
  double _autoRotation = 0;
  bool _isDragging = false;
  late AnimationController _controller;
  ui.Image? _skinTexture;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
    _controller.addListener(() {
      if (!_isDragging && mounted) {
        setState(() {
          _autoRotation += 0.01;
        });
      }
    });
    _buildTexture();
  }

  @override
  void didUpdateWidget(covariant SkinPreview3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.base != widget.base || oldWidget.overlay != widget.overlay) {
      _buildTexture();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _skinTexture?.dispose();
    super.dispose();
  }

  /// Строит ui.Image 64×64 из пиксельных буферов (overlay поверх base).
  Future<void> _buildTexture() async {
    final picture = ui.PictureRecorder();
    final canvas = Canvas(picture);
    const size = 64.0;

    for (int y = 0; y < 64; y++) {
      for (int x = 0; x < 64; x++) {
        final overlayColor = widget.overlay[y][x];
        final baseColor = widget.base[y][x];
        final color = (overlayColor != null && overlayColor.alpha > 0)
            ? overlayColor
            : baseColor;
        if (color != null && color.alpha > 0) {
          canvas.drawRect(
            Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1),
            Paint()..color = color,
          );
        }
      }
    }

    final pic = picture.endRecording();
    final newImage = await pic.toImage(size.toInt(), size.toInt());
    pic.dispose();

    if (mounted) {
      setState(() {
        _skinTexture?.dispose();
        _skinTexture = newImage;
      });
    }
  }

  void _onPanStart(DragStartDetails details) {
    setState(() => _isDragging = true);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _rotationY += details.delta.dx * 0.015;
      _rotationX += details.delta.dy * 0.015;
      // Ограничиваем наклон по X, чтобы не перевернуть модель
      _rotationX = _rotationX.clamp(-math.pi / 2.5, math.pi / 2.5);
    });
  }

  void _onPanEnd(DragEndDetails details) {
    setState(() => _isDragging = false);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: _onPanStart,
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      child: CustomPaint(
        painter: _Skin3DPainter(
          texture: _skinTexture,
          rotationY: _rotationY + _autoRotation,
          rotationX: _rotationX,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

// ============================================================================
// 3D-математика и отрисовка
// ============================================================================

class _Vec3 {
  final double x, y, z;
  const _Vec3(this.x, this.y, this.z);
  _Vec3 operator +(_Vec3 o) => _Vec3(x + o.x, y + o.y, z + o.z);
}

class _Face {
  final List<_Vec3> vertices; // 4 вершины в 3D
  final Rect uvRect;          // прямоугольник в текстуре 64×64
  final double depth;         // средняя глубина для сортировки

  _Face(this.vertices, this.uvRect, this.depth);
}

class _Skin3DPainter extends CustomPainter {
  final ui.Image? texture;
  final double rotationY;
  final double rotationX;

  _Skin3DPainter({
    required this.texture,
    required this.rotationY,
    required this.rotationX,
  });

  /// Поворот точки вокруг осей Y и X.
  _Vec3 _rotate(_Vec3 p) {
    // Поворот вокруг Y
    final cosY = math.cos(rotationY);
    final sinY = math.sin(rotationY);
    final x1 = p.x * cosY - p.z * sinY;
    final z1 = p.x * sinY + p.z * cosY;
    // Поворот вокруг X
    final cosX = math.cos(rotationX);
    final sinX = math.sin(rotationX);
    final y1 = p.y * cosX - z1 * sinX;
    final z2 = p.y * sinX + z1 * cosX;
    return _Vec3(x1, y1, z2);
  }

  /// Ортографическая проекция 3D → 2D.
  Offset _project(_Vec3 p, double cx, double cy, double scale) {
    return Offset(cx + p.x * scale, cy - p.y * scale);
  }

  /// Создаёт 6 граней куба (box) с центром в (cx, cy, cz) и размерами (w, h, d).
  /// UV-координаты берутся из vanilla skin layout.
  List<_Face> _buildBoxFaces({
    required double cx, required double cy, required double cz,
    required double w, required double h, required double d,
    required Rect uvTop, required Rect uvBottom,
    required Rect uvRight, required Rect uvFront,
    required Rect uvLeft, required Rect uvBack,
  }) {
    final hw = w / 2, hh = h / 2, hd = d / 2;
    // 8 вершин куба
    final v0 = _Vec3(cx - hw, cy + hh, cz - hd); // top-left-front
    final v1 = _Vec3(cx + hw, cy + hh, cz - hd); // top-right-front
    final v2 = _Vec3(cx + hw, cy + hh, cz + hd); // top-right-back
    final v3 = _Vec3(cx - hw, cy + hh, cz + hd); // top-left-back
    final v4 = _Vec3(cx - hw, cy - hh, cz - hd); // bottom-left-front
    final v5 = _Vec3(cx + hw, cy - hh, cz - hd); // bottom-right-front
    final v6 = _Vec3(cx + hw, cy - hh, cz + hd); // bottom-right-back
    final v7 = _Vec3(cx - hw, cy - hh, cz + hd); // bottom-left-back

    return [
      _Face([v0, v1, v2, v3], uvTop, 0),     // top
      _Face([v5, v4, v7, v6], uvBottom, 0),  // bottom
      _Face([v1, v5, v6, v2], uvRight, 0),   // right
      _Face([v0, v4, v5, v1], uvFront, 0),   // front
      _Face([v3, v7, v4, v0], uvLeft, 0),    // left
      _Face([v2, v6, v7, v3], uvBack, 0),    // back
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Фон
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = const Color(0xFF1A1A1A),
    );

    if (texture == null) {
      // Текст-заглушка
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Рисуем скин...',
          style: TextStyle(color: Colors.white70, fontSize: 16),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(size.width / 2 - tp.width / 2, size.height / 2 - tp.height / 2));
      return;
    }

    final cx = size.width / 2;
    final cy = size.height / 2;
    final scale = math.min(size.width, size.height) / 40;

    // Построение всех граней тела (vanilla 64×64 UV layout)
    // Единица = 1 пиксель скина. Модель строится в "пиксельных" координатах.
    final allFaces = <_Face>[];

    // Голова: 8×8×8, центр (0, 20, 0)
    allFaces.addAll(_buildBoxFaces(
      cx: 0, cy: 20, cz: 0, w: 8, h: 8, d: 8,
      uvTop: const Rect.fromLTWH(8, 0, 8, 8),
      uvBottom: const Rect.fromLTWH(16, 0, 8, 8),
      uvRight: const Rect.fromLTWH(0, 8, 8, 8),
      uvFront: const Rect.fromLTWH(8, 8, 8, 8),
      uvLeft: const Rect.fromLTWH(16, 8, 8, 8),
      uvBack: const Rect.fromLTWH(24, 8, 8, 8),
    ));

    // Торс: 8×12×4, центр (0, 10, 0)
    allFaces.addAll(_buildBoxFaces(
      cx: 0, cy: 10, cz: 0, w: 8, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(20, 16, 8, 4),
      uvBottom: const Rect.fromLTWH(28, 16, 8, 4),
      uvRight: const Rect.fromLTWH(16, 20, 4, 12),
      uvFront: const Rect.fromLTWH(20, 20, 8, 12),
      uvLeft: const Rect.fromLTWH(28, 20, 4, 12),
      uvBack: const Rect.fromLTWH(32, 20, 8, 12),
    ));

    // Правая рука: 4×12×4, центр (-6, 10, 0)
    allFaces.addAll(_buildBoxFaces(
      cx: -6, cy: 10, cz: 0, w: 4, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(44, 16, 4, 4),
      uvBottom: const Rect.fromLTWH(48, 16, 4, 4),
      uvRight: const Rect.fromLTWH(40, 20, 4, 12),
      uvFront: const Rect.fromLTWH(44, 20, 4, 12),
      uvLeft: const Rect.fromLTWH(48, 20, 4, 12),
      uvBack: const Rect.fromLTWH(52, 20, 4, 12),
    ));

    // Левая рука: 4×12×4, центр (6, 10, 0)
    allFaces.addAll(_buildBoxFaces(
      cx: 6, cy: 10, cz: 0, w: 4, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(36, 48, 4, 4),
      uvBottom: const Rect.fromLTWH(40, 48, 4, 4),
      uvRight: const Rect.fromLTWH(32, 52, 4, 12),
      uvFront: const Rect.fromLTWH(36, 52, 4, 12),
      uvLeft: const Rect.fromLTWH(40, 52, 4, 12),
      uvBack: const Rect.fromLTWH(44, 52, 4, 12),
    ));

    // Правая нога: 4×12×4, центр (-2, -2, 0)
    allFaces.addAll(_buildBoxFaces(
      cx: -2, cy: -2, cz: 0, w: 4, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(4, 16, 4, 4),
      uvBottom: const Rect.fromLTWH(8, 16, 4, 4),
      uvRight: const Rect.fromLTWH(0, 20, 4, 12),
      uvFront: const Rect.fromLTWH(4, 20, 4, 12),
      uvLeft: const Rect.fromLTWH(8, 20, 4, 12),
      uvBack: const Rect.fromLTWH(12, 20, 4, 12),
    ));

    // Левая нога: 4×12×4, центр (2, -2, 0)
    allFaces.addAll(_buildBoxFaces(
      cx: 2, cy: -2, cz: 0, w: 4, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(20, 48, 4, 4),
      uvBottom: const Rect.fromLTWH(24, 48, 4, 4),
      uvRight: const Rect.fromLTWH(16, 52, 4, 12),
      uvFront: const Rect.fromLTWH(20, 52, 4, 12),
      uvLeft: const Rect.fromLTWH(24, 52, 4, 12),
      uvBack: const Rect.fromLTWH(28, 52, 4, 12),
    ));

    // Применяем поворот и считаем глубину для каждой грани
    final transformedFaces = allFaces.map((face) {
      final rotated = face.vertices.map(_rotate).toList();
      final avgZ = rotated.fold<double>(0, (sum, v) => sum + v.z) / rotated.length;
      return _Face(rotated, face.uvRect, avgZ);
    }).toList();

    // Сортировка: дальние грани рисуем первыми (painter's algorithm)
    transformedFaces.sort((a, b) => b.depth.compareTo(a.depth));

    // Отрисовка каждой грани как текстурированного квада
    for (final face in transformedFaces) {
      _drawTexturedQuad(canvas, face, cx, cy, scale);
    }
  }

  void _drawTexturedQuad(Canvas canvas, _Face face, double cx, double cy, double scale) {
    final p0 = _project(face.vertices[0], cx, cy, scale);
    final p1 = _project(face.vertices[1], cx, cy, scale);
    final p2 = _project(face.vertices[2], cx, cy, scale);
    final p3 = _project(face.vertices[3], cx, cy, scale);

    // Backface culling: если нормаль смотрит от камеры — пропускаем
    final e1x = p1.dx - p0.dx, e1y = p1.dy - p0.dy;
    final e2x = p2.dx - p0.dx, e2y = p2.dy - p0.dy;
    final cross = e1x * e2y - e1y * e2x;
    if (cross > 0) return; // грань повёрнута от камеры

    // UV-координаты (в пикселях текстуры 64×64)
    final uv = face.uvRect;
    final u0 = uv.left / 64, v0 = uv.top / 64;
    final u1 = uv.right / 64, v1 = uv.bottom / 64;

    // Рисуем как два треугольника через drawVertices
    final positions = Float32List.fromList([
      p0.dx, p0.dy,  p1.dx, p1.dy,  p2.dx, p2.dy,  p3.dx, p3.dy,
    ]);
    final texCoords = Float32List.fromList([
      u0, v0,  u1, v0,  u1, v1,  u0, v1,
    ]);
    final colors = Int32List.fromList([
      0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF,
    ]);
    final indices = <int>[0, 1, 2,  0, 2, 3];

    final vertices = ui.Vertices.raw(
      VertexMode.triangles,
      positions,
      textureCoordinates: texCoords,
      colors: colors,
      indices: Uint16List.fromList(indices),
    );

    final paint = Paint()
      ..shader = ui.ImageShader(
        texture!,
        TileMode.clamp,
        TileMode.clamp,
        Float64List.fromList([
          64.0, 0, 0, 0,
          0, 64.0, 0, 0,
          0, 0, 1, 0,
          0, 0, 0, 1,
        ]),
      );

    canvas.drawVertices(vertices, BlendMode.srcOver, paint);
    vertices.dispose();
  }

  @override
  bool shouldRepaint(covariant _Skin3DPainter oldDelegate) {
    return oldDelegate.texture != texture ||
        oldDelegate.rotationY != rotationY ||
        oldDelegate.rotationX != rotationX;
  }
}