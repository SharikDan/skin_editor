import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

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
  double _rotationY = -math.pi / 6;
  double _rotationX = math.pi / 12;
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
    // ✅ ИСПРАВЛЕНО: перестраиваем текстуру при изменении данных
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

  Future<void> _buildTexture() async {
    // ✅ ИСПРАВЛЕНО: используем прямой подход через ImageDescriptor
    final pixels = Uint8List(64 * 64 * 4);
    
    for (int y = 0; y < 64; y++) {
      for (int x = 0; x < 64; x++) {
        final overlayColor = widget.overlay[y][x];
        final baseColor = widget.base[y][x];
        final color = (overlayColor != null && overlayColor.alpha > 0)
            ? overlayColor
            : baseColor;
        
        final idx = (y * 64 + x) * 4;
        if (color != null && color.alpha > 0) {
          pixels[idx] = color.red;
          pixels[idx + 1] = color.green;
          pixels[idx + 2] = color.blue;
          pixels[idx + 3] = color.alpha;
        } else {
          pixels[idx] = 0;
          pixels[idx + 1] = 0;
          pixels[idx + 2] = 0;
          pixels[idx + 3] = 0;
        }
      }
    }

    final descriptor = ui.ImmutableBuffer.fromUint8List(pixels);
    final imageDescriptor = ui.ImageDescriptor.raw(
      descriptor,
      width: 64,
      height: 64,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    
    final codec = await imageDescriptor.instantiateCodec();
    final frame = await codec.getNextFrame();
    final newImage = frame.image;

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

class _Vec3 {
  final double x, y, z;
  const _Vec3(this.x, this.y, this.z);
}

class _Face {
  final List<_Vec3> vertices;
  final Rect uvRect;
  final double depth;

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

  _Vec3 _rotate(_Vec3 p) {
    final cosY = math.cos(rotationY);
    final sinY = math.sin(rotationY);
    final x1 = p.x * cosY - p.z * sinY;
    final z1 = p.x * sinY + p.z * cosY;
    final cosX = math.cos(rotationX);
    final sinX = math.sin(rotationX);
    final y1 = p.y * cosX - z1 * sinX;
    final z2 = p.y * sinX + z1 * cosX;
    return _Vec3(x1, y1, z2);
  }

  Offset _project(_Vec3 p, double cx, double cy, double scale) {
    return Offset(cx + p.x * scale, cy - p.y * scale);
  }

  List<_Face> _buildBoxFaces({
    required double cx, required double cy, required double cz,
    required double w, required double h, required double d,
    required Rect uvTop, required Rect uvBottom,
    required Rect uvRight, required Rect uvFront,
    required Rect uvLeft, required Rect uvBack,
  }) {
    final hw = w / 2, hh = h / 2, hd = d / 2;
    final v0 = _Vec3(cx - hw, cy + hh, cz - hd);
    final v1 = _Vec3(cx + hw, cy + hh, cz - hd);
    final v2 = _Vec3(cx + hw, cy + hh, cz + hd);
    final v3 = _Vec3(cx - hw, cy + hh, cz + hd);
    final v4 = _Vec3(cx - hw, cy - hh, cz - hd);
    final v5 = _Vec3(cx + hw, cy - hh, cz - hd);
    final v6 = _Vec3(cx + hw, cy - hh, cz + hd);
    final v7 = _Vec3(cx - hw, cy - hh, cz + hd);

    return [
      _Face([v0, v1, v2, v3], uvTop, 0),
      _Face([v5, v4, v7, v6], uvBottom, 0),
      _Face([v1, v5, v6, v2], uvRight, 0),
      _Face([v0, v4, v5, v1], uvFront, 0),
      _Face([v3, v7, v4, v0], uvLeft, 0),
      _Face([v2, v6, v7, v3], uvBack, 0),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = const Color(0xFF1A1A1A),
    );

    if (texture == null) {
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Загрузка...',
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

    final allFaces = <_Face>[];

    // Голова
    allFaces.addAll(_buildBoxFaces(
      cx: 0, cy: 20, cz: 0, w: 8, h: 8, d: 8,
      uvTop: const Rect.fromLTWH(8, 0, 8, 8),
      uvBottom: const Rect.fromLTWH(16, 0, 8, 8),
      uvRight: const Rect.fromLTWH(0, 8, 8, 8),
      uvFront: const Rect.fromLTWH(8, 8, 8, 8),
      uvLeft: const Rect.fromLTWH(16, 8, 8, 8),
      uvBack: const Rect.fromLTWH(24, 8, 8, 8),
    ));

    // Торс
    allFaces.addAll(_buildBoxFaces(
      cx: 0, cy: 10, cz: 0, w: 8, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(20, 16, 8, 4),
      uvBottom: const Rect.fromLTWH(28, 16, 8, 4),
      uvRight: const Rect.fromLTWH(16, 20, 4, 12),
      uvFront: const Rect.fromLTWH(20, 20, 8, 12),
      uvLeft: const Rect.fromLTWH(28, 20, 4, 12),
      uvBack: const Rect.fromLTWH(32, 20, 8, 12),
    ));

    // Правая рука
    allFaces.addAll(_buildBoxFaces(
      cx: -6, cy: 10, cz: 0, w: 4, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(44, 16, 4, 4),
      uvBottom: const Rect.fromLTWH(48, 16, 4, 4),
      uvRight: const Rect.fromLTWH(40, 20, 4, 12),
      uvFront: const Rect.fromLTWH(44, 20, 4, 12),
      uvLeft: const Rect.fromLTWH(48, 20, 4, 12),
      uvBack: const Rect.fromLTWH(52, 20, 4, 12),
    ));

    // Левая рука
    allFaces.addAll(_buildBoxFaces(
      cx: 6, cy: 10, cz: 0, w: 4, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(36, 48, 4, 4),
      uvBottom: const Rect.fromLTWH(40, 48, 4, 4),
      uvRight: const Rect.fromLTWH(32, 52, 4, 12),
      uvFront: const Rect.fromLTWH(36, 52, 4, 12),
      uvLeft: const Rect.fromLTWH(40, 52, 4, 12),
      uvBack: const Rect.fromLTWH(44, 52, 4, 12),
    ));

    // Правая нога
    allFaces.addAll(_buildBoxFaces(
      cx: -2, cy: -2, cz: 0, w: 4, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(4, 16, 4, 4),
      uvBottom: const Rect.fromLTWH(8, 16, 4, 4),
      uvRight: const Rect.fromLTWH(0, 20, 4, 12),
      uvFront: const Rect.fromLTWH(4, 20, 4, 12),
      uvLeft: const Rect.fromLTWH(8, 20, 4, 12),
      uvBack: const Rect.fromLTWH(12, 20, 4, 12),
    ));

    // Левая нога
    allFaces.addAll(_buildBoxFaces(
      cx: 2, cy: -2, cz: 0, w: 4, h: 12, d: 4,
      uvTop: const Rect.fromLTWH(20, 48, 4, 4),
      uvBottom: const Rect.fromLTWH(24, 48, 4, 4),
      uvRight: const Rect.fromLTWH(16, 52, 4, 12),
      uvFront: const Rect.fromLTWH(20, 52, 4, 12),
      uvLeft: const Rect.fromLTWH(24, 52, 4, 12),
      uvBack: const Rect.fromLTWH(28, 52, 4, 12),
    ));

    final transformedFaces = allFaces.map((face) {
      final rotated = face.vertices.map(_rotate).toList();
      final avgZ = rotated.fold<double>(0, (sum, v) => sum + v.z) / rotated.length;
      return _Face(rotated, face.uvRect, avgZ);
    }).toList();

    transformedFaces.sort((a, b) => b.depth.compareTo(a.depth));

    for (final face in transformedFaces) {
      _drawTexturedQuad(canvas, face, cx, cy, scale);
    }
  }

  void _drawTexturedQuad(Canvas canvas, _Face face, double cx, double cy, double scale) {
    final p0 = _project(face.vertices[0], cx, cy, scale);
    final p1 = _project(face.vertices[1], cx, cy, scale);
    final p2 = _project(face.vertices[2], cx, cy, scale);
    final p3 = _project(face.vertices[3], cx, cy, scale);

    final e1x = p1.dx - p0.dx, e1y = p1.dy - p0.dy;
    final e2x = p2.dx - p0.dx, e2y = p2.dy - p0.dy;
    final cross = e1x * e2y - e1y * e2x;
    if (cross > 0) return;

    final uv = face.uvRect;
    final u0 = uv.left / 64, v0 = uv.top / 64;
    final u1 = uv.right / 64, v1 = uv.bottom / 64;

    final positions = Float32List.fromList([
      p0.dx, p0.dy, p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy,
    ]);
    final texCoords = Float32List.fromList([
      u0, v0, u1, v0, u1, v1, u0, v1,
    ]);
    final colors = Int32List.fromList([
      0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF,
    ]);
    final indices = <int>[0, 1, 2, 0, 2, 3];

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