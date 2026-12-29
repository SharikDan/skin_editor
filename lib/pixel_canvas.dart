import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'uv_schemes.dart';

enum DrawMode { pencil, eraser, picker, fill }

class PixelCanvas extends StatefulWidget {
  final List<List<Color?>> pixels;
  final ui.Image? referenceImage;
  final double referenceOpacity;
  final bool showGrid;
  final bool showUvTemplate;
  final DrawMode drawMode;
  final List<String>? allowedRegions;

  final Function(int x, int y) onPixelTouched;
  final Function(Color color) onPicked;
  final VoidCallback onStrokeStart;
  final VoidCallback onStrokeEnd;
  final Function(int startX, int startY)? onFillRequested;

  const PixelCanvas({
    super.key,
    required this.pixels,
    this.referenceImage,
    this.referenceOpacity = 0.5,
    this.showGrid = true,
    this.showUvTemplate = true,
    this.drawMode = DrawMode.pencil,
    this.allowedRegions,
    required this.onPixelTouched,
    required this.onPicked,
    required this.onStrokeStart,
    required this.onStrokeEnd,
    this.onFillRequested,
  });

  @override
  State<PixelCanvas> createState() => _PixelCanvasState();
}

class _PixelCanvasState extends State<PixelCanvas> {
  bool _isDrawing = false;

  static const List<UvRegion> uvRegions = [
    UvRegion(0, 0, 7, 7, 'Head base'),
    UvRegion(32, 0, 39, 7, 'Head overlay'),
    UvRegion(16, 16, 39, 31, 'Torso base'),
    UvRegion(16, 32, 39, 47, 'Torso overlay'),
    UvRegion(40, 16, 47, 31, 'R-Arm base'),
    UvRegion(40, 32, 47, 47, 'R-Arm overlay'),
    UvRegion(32, 48, 39, 63, 'L-Arm base'),
    UvRegion(48, 48, 55, 63, 'L-Arm overlay'),
    UvRegion(0, 16, 15, 31, 'R-Leg base'),
    UvRegion(0, 32, 15, 47, 'R-Leg overlay'),
    UvRegion(16, 48, 31, 63, 'L-Leg base'),
    UvRegion(0, 48, 15, 63, 'L-Leg overlay'),
  ];

  (int, int)? _pixelAt(Offset localPosition) {
    final size = context.size;
    if (size == null) return null;
    final px = (localPosition.dx / size.width * 64).floor();
    final py = (localPosition.dy / size.height * 64).floor();
    if (px < 0 || px >= 64 || py < 0 || py >= 64) return null;
    return (px, py);
  }

  bool _isInAllowedRegion(int x, int y) {
    if (widget.allowedRegions == null || widget.allowedRegions!.isEmpty) return true;
    for (final region in uvRegions) {
      if (widget.allowedRegions!.contains(region.label) && region.contains(x, y)) {
        return true;
      }
    }
    return false;
  }

  void _handleTap(Offset localPosition) {
    final pixel = _pixelAt(localPosition);
    if (pixel == null) return;
    final (x, y) = pixel;

    switch (widget.drawMode) {
      case DrawMode.picker:
        widget.onPicked(widget.pixels[y][x] ?? const Color(0x00000000));
        break;
      case DrawMode.fill:
        widget.onFillRequested?.call(x, y);
        break;
      case DrawMode.pencil:
      case DrawMode.eraser:
        if (_isInAllowedRegion(x, y)) {
          widget.onStrokeStart();
          widget.onPixelTouched(x, y);
          widget.onStrokeEnd();
        }
        break;
    }
  }

  void _startDrawing(Offset position) {
    final pixel = _pixelAt(position);
    if (pixel == null) return;
    final (x, y) = pixel;

    if (widget.drawMode == DrawMode.picker || widget.drawMode == DrawMode.fill) {
      _handleTap(position);
      return;
    }
    if (!_isInAllowedRegion(x, y)) return;

    setState(() => _isDrawing = true);
    widget.onStrokeStart();
    widget.onPixelTouched(x, y);
  }

  void _updateDrawing(Offset position) {
    if (!_isDrawing) return;
    final pixel = _pixelAt(position);
    if (pixel == null) return;
    final (x, y) = pixel;
    if (!_isInAllowedRegion(x, y)) return;
    widget.onPixelTouched(x, y);
  }

  void _endDrawing() {
    if (_isDrawing) {
      setState(() => _isDrawing = false);
      widget.onStrokeEnd();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (details) => _handleTap(details.localPosition),
      onPanStart: (details) => _startDrawing(details.localPosition),
      onPanUpdate: (details) => _updateDrawing(details.localPosition),
      onPanEnd: (_) => _endDrawing(),
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          painter: _PixelPainter(
            pixels: widget.pixels,
            referenceImage: widget.referenceImage,
            referenceOpacity: widget.referenceOpacity,
            showGrid: widget.showGrid,
            showUvTemplate: widget.showUvTemplate && widget.showGrid,
            allowedRegions: widget.allowedRegions,
          ),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFFF003C), width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ),
    );
  }
}

class _PixelPainter extends CustomPainter {
  final List<List<Color?>> pixels;
  final ui.Image? referenceImage;
  final double referenceOpacity;
  final bool showGrid;
  final bool showUvTemplate;
  final List<String>? allowedRegions;

  _PixelPainter({
    required this.pixels,
    this.referenceImage,
    this.referenceOpacity = 0.5,
    this.showGrid = true,
    this.showUvTemplate = true,
    this.allowedRegions,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pixelSize = size.width / 64;

    // Фон
    canvas.drawColor(const Color(0xFF2A2A2A), BlendMode.src);

    // Референс (умное масштабирование с сохранением качества)
    if (referenceImage != null) {
      canvas.save();
      final scaleX = size.width / referenceImage!.width;
      final scaleY = size.height / referenceImage!.height;
      final scale = scaleX < scaleY ? scaleX : scaleY;

      canvas.scale(scale, scale);

      final offsetX = (size.width / scale - referenceImage!.width) / 2.0;
      final offsetY = (size.height / scale - referenceImage!.height) / 2.0;

      final rect = Rect.fromLTWH(
        offsetX, offsetY,
        referenceImage!.width.toDouble(),
        referenceImage!.height.toDouble(),
      );

      canvas.saveLayer(rect, Paint()..color = Colors.white.withOpacity(referenceOpacity));
      canvas.drawImage(referenceImage!, Offset(offsetX, offsetY), Paint());
      canvas.restore();
      canvas.restore();
    }

    // Пиксели
    for (int y = 0; y < 64; y++) {
      for (int x = 0; x < 64; x++) {
        final color = pixels[y][x];
        if (color != null && color.alpha > 0) {
          canvas.drawRect(
            Rect.fromLTWH(x * pixelSize, y * pixelSize, pixelSize, pixelSize),
            Paint()..color = color,
          );
        }
      }
    }

    // Затемнение областей вне allowedRegions
    if (allowedRegions != null && allowedRegions!.isNotEmpty) {
      final dimPaint = Paint()..color = Colors.black.withOpacity(0.6);
      for (int y = 0; y < 64; y++) {
        for (int x = 0; x < 64; x++) {
          bool inRegion = false;
          for (final region in _PixelCanvasState.uvRegions) {
            if (allowedRegions!.contains(region.label) && region.contains(x, y)) {
              inRegion = true;
              break;
            }
          }
          if (!inRegion) {
            canvas.drawRect(
              Rect.fromLTWH(x * pixelSize, y * pixelSize, pixelSize, pixelSize),
              dimPaint,
            );
          }
        }
      }
    }

    // Сетка
    if (showGrid) {
      final gridPaint = Paint()
        ..color = Colors.white.withOpacity(0.15)
        ..strokeWidth = 0.5;
      for (int i = 0; i <= 64; i++) {
        final pos = i * pixelSize;
        canvas.drawLine(Offset(pos, 0), Offset(pos, size.height), gridPaint);
        canvas.drawLine(Offset(0, pos), Offset(size.width, pos), gridPaint);
      }
    }

    // UV-шаблон
    if (showUvTemplate) {
      final uvPaint = Paint()
        ..color = Colors.yellow.withOpacity(0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (final region in _PixelCanvasState.uvRegions) {
        canvas.drawRect(
          Rect.fromLTWH(
            region.x1 * pixelSize,
            region.y1 * pixelSize,
            (region.x2 - region.x1 + 1) * pixelSize,
            (region.y2 - region.y1 + 1) * pixelSize,
          ),
          uvPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelPainter oldDelegate) {
    // Всегда перерисовываем — пиксели мутируют на месте
    return true;
  }
}