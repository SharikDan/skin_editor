import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class UvRegion {
  final int x1, y1, x2, y2;
  final String label;
  const UvRegion(this.x1, this.y1, this.x2, this.y2, this.label);
}

class PixelCanvas extends StatefulWidget {
  final int size;
  final List<Color?> pixels;
  final Color currentColor;
  final bool eraser;
  final bool picker;
  final ui.Image? referenceImage;
  final double referenceOpacity;
  final bool showUvTemplate;
  final void Function(int index, Color? color) onPixelChanged;
  final void Function(Color color) onPicked;
  final VoidCallback? onStrokeStart;
  final VoidCallback? onStrokeEnd;

  const PixelCanvas({
    super.key,
    required this.size,
    required this.pixels,
    required this.currentColor,
    required this.eraser,
    required this.picker,
    required this.onPixelChanged,
    required this.onPicked,
    this.referenceImage,
    this.referenceOpacity = 0.5,
    this.showUvTemplate = false,
    this.onStrokeStart,
    this.onStrokeEnd,
  });

  @override
  State<PixelCanvas> createState() => _PixelCanvasState();
}

class _PixelCanvasState extends State<PixelCanvas> {
  bool _strokeActive = false;

  void _paintAt(Offset local, Size box) {
    final cell = box.width / widget.size;
    final x = (local.dx / cell).floor();
    final y = (local.dy / cell).floor();
    if (x < 0 || y < 0 || x >= widget.size || y >= widget.size) return;
    final index = y * widget.size + x;

    if (widget.picker) {
      final c = widget.pixels[index];
      if (c != null) widget.onPicked(c);
      return;
    }

    final newColor = widget.eraser ? null : widget.currentColor;
    if (widget.pixels[index] != newColor) {
      widget.onPixelChanged(index, newColor);
    }
  }

  void _startStroke(Offset local, Size box) {
    if (!_strokeActive) {
      _strokeActive = true;
      widget.onStrokeStart?.call();
    }
    _paintAt(local, box);
  }

  void _endStroke() {
    if (_strokeActive) {
      _strokeActive = false;
      widget.onStrokeEnd?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth;
        final box = Size(side, side);
        return GestureDetector(
          onPanStart: (d) => _startStroke(d.localPosition, box),
          onPanUpdate: (d) => _paintAt(d.localPosition, box),
          onPanEnd: (_) => _endStroke(),
          onPanCancel: _endStroke,
          onTapDown: (d) => _startStroke(d.localPosition, box),
          onTapUp: (_) => _endStroke(),
          onTapCancel: _endStroke,
          child: CustomPaint(
            size: box,
            painter: _PixelPainter(
              size: widget.size,
              pixels: widget.pixels,
              referenceImage: widget.referenceImage,
              referenceOpacity: widget.referenceOpacity,
              showUvTemplate: widget.showUvTemplate,
            ),
          ),
        );
      },
    );
  }
}

class _PixelPainter extends CustomPainter {
  final int size;
  final List<Color?> pixels;
  final ui.Image? referenceImage;
  final double referenceOpacity;
  final bool showUvTemplate;

  _PixelPainter({
    required this.size,
    required this.pixels,
    this.referenceImage,
    this.referenceOpacity = 0.5,
    this.showUvTemplate = false,
  });

  static const _uvRegions = [
    UvRegion(0, 0, 31, 15, 'Head base'),
    UvRegion(32, 0, 63, 15, 'Head overlay'),
    UvRegion(16, 16, 39, 31, 'Torso base'),
    UvRegion(16, 32, 39, 47, 'Torso overlay'),
    UvRegion(40, 16, 55, 31, 'R-Arm base'),
    UvRegion(40, 32, 55, 47, 'R-Arm ovl'),
    UvRegion(0, 16, 15, 31, 'R-Leg base'),
    UvRegion(0, 32, 15, 47, 'R-Leg ovl'),
    UvRegion(16, 48, 31, 63, 'L-Leg base'),
    UvRegion(0, 48, 15, 63, 'L-Leg ovl'),
    UvRegion(32, 48, 47, 63, 'L-Arm base'),
    UvRegion(48, 48, 63, 63, 'L-Arm ovl'),
  ];

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final cell = canvasSize.width / size;
    final bg = Paint()..color = const Color(0xFF1A1A1A);
    canvas.drawRect(Offset.zero & canvasSize, bg);

    if (referenceImage != null) {
      canvas.saveLayer(
        Offset.zero & canvasSize,
        Paint()..color = Colors.white.withOpacity(referenceOpacity),
      );
      canvas.drawImageRect(
        referenceImage!,
        Rect.fromLTWH(
          0,
          0,
          referenceImage!.width.toDouble(),
          referenceImage!.height.toDouble(),
        ),
        Offset.zero & canvasSize,
        Paint()..filterQuality = FilterQuality.none,
      );
      canvas.restore();
    }

    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final c = pixels[y * size + x];
        if (c != null) {
          final p = Paint()..color = c;
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), p);
        }
      }
    }

    final grid = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..strokeWidth = 0.5;
    for (var i = 0; i <= size; i++) {
      final d = i * cell;
      canvas.drawLine(Offset(d, 0), Offset(d, canvasSize.height), grid);
      canvas.drawLine(Offset(0, d), Offset(canvasSize.width, d), grid);
    }

    if (showUvTemplate) {
      final fill = Paint()
        ..color = Colors.cyan.withOpacity(0.06)
        ..style = PaintingStyle.fill;
      final border = Paint()
        ..color = Colors.cyan.withOpacity(0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;

      for (final r in _uvRegions) {
        final rect = Rect.fromLTWH(
          r.x1 * cell,
          r.y1 * cell,
          (r.x2 - r.x1 + 1) * cell,
          (r.y2 - r.y1 + 1) * cell,
        );
        canvas.drawRect(rect, fill);
        canvas.drawRect(rect, border);

        final tp = TextPainter(
          text: TextSpan(
            text: r.label,
            style: const TextStyle(
              color: Colors.cyan,
              fontSize: 9,
              fontWeight: FontWeight.bold,
              backgroundColor: Colors.black54,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(rect.left + 2, rect.top + 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelPainter old) =>
      old.pixels != pixels ||
      old.referenceImage != referenceImage ||
      old.referenceOpacity != referenceOpacity ||
      old.showUvTemplate != showUvTemplate;
}