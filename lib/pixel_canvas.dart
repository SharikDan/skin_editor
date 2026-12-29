import 'package:flutter/material.dart';

class PixelCanvas extends StatefulWidget {
  final int size;
  final List<Color?> pixels;
  final Color currentColor;
  final bool eraser;
  final bool picker;
  final void Function(int index, Color? color) onPixelChanged;
  final void Function(Color color) onPicked;

  const PixelCanvas({
    super.key,
    required this.size,
    required this.pixels,
    required this.currentColor,
    required this.eraser,
    required this.picker,
    required this.onPixelChanged,
    required this.onPicked,
  });

  @override
  State<PixelCanvas> createState() => _PixelCanvasState();
}

class _PixelCanvasState extends State<PixelCanvas> {
  double _scale = 8.0;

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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth;
        return GestureDetector(
          onPanUpdate: (d) => _paintAt(d.localPosition, Size(side, side)),
          onTapDown: (d) => _paintAt(d.localPosition, Size(side, side)),
          child: CustomPaint(
            size: Size(side, side),
            painter: _PixelPainter(
              size: widget.size,
              pixels: widget.pixels,
              scale: _scale,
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
  final double scale;

  _PixelPainter({required this.size, required this.pixels, required this.scale});

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final cell = canvasSize.width / size;
    final bg = Paint()..color = const Color(0xFF1A1A1A);
    canvas.drawRect(Offset.zero & canvasSize, bg);

    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final c = pixels[y * size + x];
        if (c != null) {
          final p = Paint()..color = c;
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), p);
        }
      }
    }

    // сетка
    final grid = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..strokeWidth = 0.5;
    for (var i = 0; i <= size; i++) {
      final d = i * cell;
      canvas.drawLine(Offset(d, 0), Offset(d, canvasSize.height), grid);
      canvas.drawLine(Offset(0, d), Offset(canvasSize.width, d), grid);
    }
  }

  @override
  bool shouldRepaint(covariant _PixelPainter old) => true;
}