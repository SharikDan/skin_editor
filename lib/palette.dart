import 'dart:ui';

class SkinPalette {
  static const Map<String, Color> defaults = {
    'K': Color(0xFF0E0710), // чёрный
    'P': Color(0xFF1F0D17), // сливово-чёрный
    'M': Color(0xFF3A0C1A), // бордовый
    'B': Color(0xFF7D1126), // багровый
    'S': Color(0xFFEED2D9), // кожа
    'W': Color(0xFFFAF3F7), // белый
    'R': Color(0xFFC41E3A), // красный
    'G': Color(0xFF9C9096), // серый
    'D': Color(0xFF6A0D1E), // тень красного
    'H': Color(0xFFD96B80), // румянец
  };
}

String toHex(Color color) {
  return '#${color.value.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
}

Color fromHex(String hex) {
  if (!hex.startsWith('#')) {
    throw FormatException('HEX должен начинаться с #');
  }
  final hexString = hex.substring(1);
  if (hexString.length != 6) {
    throw FormatException('HEX должен быть в формате #RRGGBB');
  }
  return Color(int.parse('FF$hexString', radix: 16));
}