import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

class UvRegion {
  final double x1, y1, x2, y2;
  final String label;

  const UvRegion(this.x1, this.y1, this.x2, this.y2, this.label);

  bool contains(int x, int y) {
    return x >= x1 && x <= x2 && y >= y1 && y <= y2;
  }
}

class PixelCanvas extends StatefulWidget {
  final List<List<Color?>> pixels;
  final img.Image? referenceImage;
  final double referenceOpacity;
  final bool showGrid;
  final bool showUvTemplate;
  final Function(int x, int y, Color color) onPixelChanged;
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
    required this.onPixelChanged,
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
  Offset? _lastPosition;

  static const List<UvRegion> uvRegions = [
    // Head
    UvRegion(0, 0, 7, 7, 'Head base'),
    UvRegion(8, 0, 15, 7, 'Head overlay'),
    // Torso
    UvRegion(16, 16, 39, 31, 'Torso base'),
    UvRegion(40, 16, 63, 31, 'Torso overlay'),
    // Right Arm
    UvRegion(40, 16, 47, 31, 'R-Arm base'),
    UvRegion(48, 16, 55, 31, 'R-Arm overlay'),
    // Left Arm
    UvRegion(32, 48, 39, 63, 'L-Arm base'),
    UvRegion(48, 48, 55, 63, 'L-Arm overlay'),
    // Right Leg
    UvRegion(0, 16, 7, 31, 'R-Leg base'),
    UvRegion(0, 32, 7, 47, 'R-Leg overlay'),
    // Left Leg
    UvRegion(16, 48, 23, 63, 'L-Leg base'),
    UvRegion(0, 48, 7, 63, 'L-Leg overlay'),
  ];

  void _handleTap(Offset localPosition) {
    final size = context.size;
    if (size == null) return;

    final pixelX = (localPosition.dx / size.width * 64).floor();
    final pixelY = (localPosition.dy / size.height * 64).floor();

    if (pixelX < 0 || pixelX >= 64 || pixelY < 0 || pixelY >= 64) return;

    widget.onPicked(widget.pixels[pixelY][pixelX] ?? Colors.transparent);
  }

  void _handleFillTap(Offset localPosition) {
    final size = context.size;
    if (size == null || widget.onFillRequested == null) return;

    final pixelX = (localPosition.dx / size.width * 64).floor();
    final pixelY = (localPosition.dy / size.height * 64).floor();

    if (pixelX < 0 || pixelX >= 64 || pixelY < 0 || pixelY >= 64) return;

    widget.onFillRequested!(pixelX, pixelY);
  }

  void _startDrawing(Offset position) {
    setState(() {
      _isDrawing = true;
      _lastPosition = position;
    });
    widget.onStrokeStart();
    _drawPixel(position);
  }

  void _updateDrawing(Offset position) {
    if (!_isDrawing) return;
    _drawPixel(position);
    setState(() {
      _lastPosition = position;
    });
  }

  void _endDrawing() {
    if (_isDrawing) {
      setState(() {
        _isDrawing = false;
        _lastPosition = null;
      });
      widget.onStrokeEnd();
    }
  }

  void _drawPixel(Offset position) {
    final size = context.size;
    if (size == null) return;

    final pixelX = (position.dx / size.width * 64).floor();
    final pixelY = (position.dy / size.height * 64).floor();

    if (pixelX < 0 || pixelX >= 64 || pixelY < 0 || pixelY >= 64) return;

    // Логика рисования управляется из editor_screen через onPixelChanged
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (details) {
        // Режим определяется родителем
        _handleTap(details.localPosition);
      },
      onPanStart: (details) {
        _startDrawing(details.localPosition);
      },
      onPanUpdate: (details) {
        _updateDrawing(details.localPosition);
      },
      onPanEnd: (_) {
        _endDrawing();
      },
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          painter: _PixelPainter(
            pixels: widget.pixels,
            referenceImage: widget.referenceImage,
            referenceOpacity: widget.referenceOpacity,
            showGrid: widget.showGrid,
            showUvTemplate: widget.showUvTemplate && widget.showGrid,
          ),
        ),
      ),
    );
  }
}

class _PixelPainter extends CustomPainter {
  final List<List<Color?>> pixels;
  final img.Image? referenceImage;
  final double referenceOpacity;
  final bool showGrid;
  final bool showUvTemplate;

  _PixelPainter({
    required this.pixels,
    this.referenceImage,
    this.referenceOpacity = 0.5,
    this.showGrid = true,
    this.showUvTemplate = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pixelSize = size.width / 64;

    // Фон
    canvas.drawColor(const Color(0xFF2A2A2A), BlendMode.src);

    // Референс
    if (referenceImage != null) {
      final bytes = referenceImage!.getBytes();
      final image = ImageDescriptor.raw(
        RawImageData(
          bytes.buffer.asUint8List(),
          width: referenceImage!.width,
          height: referenceImage!.height,
          rowBytes: referenceImage!.width * 4,
        ),
        width: referenceImage!.width,
        height: referenceImage!.height,
        pixelFormat: PixelFormat.rgba8888,
      ).instantiateSync();
      
      if (image != null) {
        canvas.save();
        canvas.scale(size.width / referenceImage!.width);
        final paint = Paint()..opacity = referenceOpacity;
        canvas.drawImage(image, Offset.zero, paint);
        canvas.restore();
      }
    }

    // Пиксели
    for (int y = 0; y < 64; y++) {
      for (int x = 0; x < 64; x++) {
        final color = pixels[y][x];
        if (color != null && color.alpha > 0) {
          final rect = Rect.fromLTWH(
            x * pixelSize,
            y * pixelSize,
            pixelSize,
            pixelSize,
          );
          canvas.drawRect(rect, Paint()..color = color);
        }
      }
    }

    // Сетка
    if (showGrid) {
      final gridPaint = Paint()
        ..color = Colors.white.withOpacity(0.1)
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
        ..color = Colors.yellow.withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;

      final textPainter = TextPainter(
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      );

      for (final region in _PixelCanvasState.uvRegions) {
        final rect = Rect.fromLTWH(
          region.x1 * pixelSize,
          region.y1 * pixelSize,
          (region.x2 - region.x1 + 1) * pixelSize,
          (region.y2 - region.y1 + 1) * pixelSize,
        );
        canvas.drawRect(rect, uvPaint);

        textPainter.text = TextSpan(
          text: region.label,
          style: TextStyle(
            color: Colors.yellow.withOpacity(0.7),
            fontSize: pixelSize * 0.4,
          ),
        );
        textPainter.layout();
        textPainter.paint(
          canvas,
          Offset(
            rect.left + (rect.width - textPainter.width) / 2,
            rect.top + (rect.height - textPainter.height) / 2,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelPainter oldDelegate) {
    return oldDelegate.pixels != pixels ||
        oldDelegate.referenceImage != referenceImage ||
        oldDelegate.referenceOpacity != referenceOpacity ||
        oldDelegate.showGrid != showGrid ||
        oldDelegate.showUvTemplate != showUvTemplate;
  }
}