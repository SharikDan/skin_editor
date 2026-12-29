import 'package:flutter/material.dart';

class SkinPalette {
  // Базовые цвета из ТЗ
  static const Map<String, Color> defaults = {
    'K': Color(0xFF0E0710),
    'P': Color(0xFF1F0D17),
    'M': Color(0xFF3A0C1A),
    'B': Color(0xFF7D1126),
    'S': Color(0xFFEED2D9),
    'W': Color(0xFFFAF3F7),
    'R': Color(0xFFC41E3A),
    'G': Color(0xFF9C9096),
    'D': Color(0xFF6A0D1E),
    'H': Color(0xFFD96B80),
  };

  static String toHex(Color c) {
    final r = (c.red).toRadixString(16).padLeft(2, '0');
    final g = (c.green).toRadixString(16).padLeft(2, '0');
    final b = (c.blue).toRadixString(16).padLeft(2, '0');
    return '#${(r + g + b).toUpperCase()}';
  }

  static Color? fromHex(String hex) {
    var h = hex.trim().replaceAll('#', '');
    if (h.length == 6) h = 'FF$h';
    if (h.length != 8) return null;
    final v = int.tryParse(h, radix: 16);
    if (v == null) return null;
    return Color(v);
  }
}