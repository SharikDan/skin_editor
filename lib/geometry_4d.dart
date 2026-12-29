import 'dart:convert';

/// 4D-элемент (кость + кубы) в стиле Bedrock geometry.json.
class FourDElement {
  final String name;
  final String bone; // head | body | tail_parent
  final List<int> origin; // [x,y,z] в пикселях (мировые координаты)
  final List<int> size;   // [w,h,d]
  final List<List<int>> uv; // по 2 числа на грань: top,bottom,right,front,left,back
  final List<double> rotation;

  const FourDElement({
    required this.name,
    required this.bone,
    required this.origin,
    required this.size,
    required this.uv,
    this.rotation = const [0, 0, 0],
  });
}

class NekoGeometry {
  /// Уши + хвост, текстуры в свободной зоне (0,48)-(15,63).
  static const elements = <FourDElement>[
    FourDElement(
      name: 'ear_left', bone: 'head',
      origin: [-3, 32, 4], size: [2, 3, 1],
      uv: [[0, 48], [0, 51], [1, 50], [0, 50], [2, 50], [3, 48]],
      rotation: [0, 0, -15],
    ),
    FourDElement(
      name: 'ear_right', bone: 'head',
      origin: [1, 32, 4], size: [2, 3, 1],
      uv: [[0, 48], [0, 51], [1, 50], [0, 50], [2, 50], [3, 48]],
      rotation: [0, 0, 15],
    ),
    FourDElement(
      name: 'tail_1', bone: 'body',
      origin: [0, 8, -4], size: [3, 3, 3],
      uv: [[4, 48], [4, 48], [4, 48], [4, 48], [4, 48], [4, 48]],
      rotation: [-30, 0, 0],
    ),
    FourDElement(
      name: 'tail_2', bone: 'tail_parent',
      origin: [0, 6, -6], size: [3, 3, 2],
      uv: [[7, 48], [7, 48], [7, 48], [7, 48], [7, 48], [7, 48]],
      rotation: [-20, 0, 0],
    ),
    FourDElement(
      name: 'tail_tip', bone: 'tail_parent',
      origin: [0, 4, -7], size: [3, 2, 2],
      uv: [[10, 48], [10, 48], [10, 48], [10, 48], [10, 48], [10, 48]],
      rotation: [-10, 0, 0],
    ),
  ];

  /// JSON-манифест кастомных элементов (для редактора / будущего .mcpack).
  static String toJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'format_version': '1.12.0',
      'elements': elements
          .map((e) => {
                'name': e.name,
                'bone': e.bone,
                'origin': e.origin,
                'size': e.size,
                'uv': e.uv,
                'rotation': e.rotation,
              })
          .toList(),
    });
  }

  /// Bedrock geometry.json (скелет для модели с ушами/хвостом).
  static String toBedrockGeometry() {
    return const JsonEncoder.withIndent('  ').convert({
      'format_version': '1.12.0',
      'minecraft:geometry': [
        {
          'description': {
            'identifier': 'geometry.neko_skin',
            'texture_width': 64,
            'texture_height': 64,
          },
          'bones': [
            {
              'name': 'head', 'parent': 'body', 'pivot': [0, 24, 0],
              'cubes': elements
                  .where((e) => e.bone == 'head')
                  .map((e) => {
                        'origin': e.origin,
                        'size': e.size,
                        'pivot': e.origin,
                        'rotation': e.rotation,
                        'uv': [e.uv[2][0], e.uv[2][1]],
                      })
                  .toList(),
            },
            {
              'name': 'tail_parent', 'parent': 'body', 'pivot': [0, 12, -2],
              'cubes': elements
                  .where((e) => e.bone != 'head')
                  .map((e) => {
                        'origin': e.origin,
                        'size': e.size,
                        'pivot': e.origin,
                        'rotation': e.rotation,
                        'uv': [e.uv[0][0], e.uv[0][1]],
                      })
                  .toList(),
            },
          ],
        },
      ],
    });
  }
}