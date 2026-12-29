import 'dart:ui';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;

class SkinExporter {
  static Future<File> export({
    required List<List<Color?>> base,
    List<List<Color?>>? overlay,
  }) async {
    final image = img.Image(width: 64, height: 64);
    
    for (int y = 0; y < 64; y++) {
      for (int x = 0; x < 64; x++) {
        final baseColor = base[y][x];
        final overlayColor = overlay != null ? overlay[y][x] : null;
        
        Color? finalColor;
        if (overlayColor != null && overlayColor.alpha > 0) {
          finalColor = overlayColor;
        } else if (baseColor != null && baseColor.alpha > 0) {
          finalColor = baseColor;
        }
        
        if (finalColor != null) {
          image.setPixelRgba(
            x,
            y,
            finalColor.red,
            finalColor.green,
            finalColor.blue,
            finalColor.alpha,
          );
        } else {
          image.setPixelRgba(x, y, 0, 0, 0, 0);
        }
      }
    }
    
    final pngBytes = img.encodePng(image);
    final directory = await getApplicationDocumentsDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${directory.path}/skin_$timestamp.png');
    await file.writeAsBytes(pngBytes);
    
    return file;
  }
}