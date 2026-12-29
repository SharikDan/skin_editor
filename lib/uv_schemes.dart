import 'dart:convert';
import 'dart:ui';
import 'pixel_canvas.dart';

/// Схема раскладки UV для скина.
class UvScheme {
  final String name;
  final List<UvRegion> regions;

  const UvScheme({required this.name, required this.regions});

  String toJson() => jsonEncode({
        'name': name,
        'regions': regions
            .map((r) => {
                  'x1': r.x1,
                  'y1': r.y1,
                  'x2': r.x2,
                  'y2': r.y2,
                  'label': r.label,
                })
            .toList(),
      });

  static UvScheme fromJson(String json) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    final regions = (map['regions'] as List).map((r) {
      final m = r as Map<String, dynamic>;
      return UvRegion(
        (m['x1'] as num).toDouble(),
        (m['y1'] as num).toDouble(),
        (m['x2'] as num).toDouble(),
        (m['y2'] as num).toDouble(),
        m['label'] as String,
      );
    }).toList();
    return UvScheme(name: map['name'] as String, regions: regions);
  }
}

/// Vanilla Minecraft 64×64 схема.
const vanillaScheme = UvScheme(
  name: 'Vanilla 64×64',
  regions: [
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
  ],
);

/// Группировка регионов по частям тела.
const bodyParts = <String, List<String>>{
  'Всё': [
    'Head base', 'Head overlay',
    'Torso base', 'Torso overlay',
    'R-Arm base', 'R-Arm overlay',
    'L-Arm base', 'L-Arm overlay',
    'R-Leg base', 'R-Leg overlay',
    'L-Leg base', 'L-Leg overlay',
  ],
  'Голова': ['Head base', 'Head overlay'],
  'Торс': ['Torso base', 'Torso overlay'],
  'Правая рука': ['R-Arm base', 'R-Arm overlay'],
  'Левая рука': ['L-Arm base', 'L-Arm overlay'],
  'Правая нога': ['R-Leg base', 'R-Leg overlay'],
  'Левая нога': ['L-Leg base', 'L-Leg overlay'],
  'Только base': [
    'Head base', 'Torso base', 'R-Arm base', 'L-Arm base',
    'R-Leg base', 'L-Leg base',
  ],
  'Только overlay (одежда)': [
    'Head overlay', 'Torso overlay', 'R-Arm overlay', 'L-Arm overlay',
    'R-Leg overlay', 'L-Leg overlay',
  ],
};