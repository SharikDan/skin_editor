import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class SkinExporter {
  static Future<File> export({
    required List<Color?> base,
    required List<Color?> overlay,
  }) async {
    final image = img.Image(width: 64, height: 64, numChannels: 4);

    for (var y = 0; y < 64; y++) {
      for (var x = 0; x < 64; x++) {
        final i = y * 64 + x;
        final c = overlay[i] ?? base[i];
        if (c == null) {
          image.setPixelRgba(x, y, 0, 0, 0, 0);
        } else {
          image.setPixelRgba(
            x,
            y,
            (c.red * 255).round(),
            (c.green * 255).round(),
            (c.blue * 255).round(),
            (c.alpha * 255).round(),
          );
        }
      }
    }

    final bytes = Uint8List.fromList(img.encodePng(image));
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/skin_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(bytes);
    return file;
  }
}