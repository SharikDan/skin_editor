import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'palette.dart';
import 'pixel_canvas.dart';
import 'skin_exporter.dart';
import 'skin_preview_3d.dart';
import 'uv_schemes.dart';
import 'skin_ai.dart';
import 'skin_templates.dart';
import 'geometry_4d.dart';

class _HistoryEntry {
  final List<List<Color?>> base;
  final List<List<Color?>> overlay;
  _HistoryEntry(this.base, this.overlay);
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late List<List<Color?>> _base;
  late List<List<Color?>> _overlay;
  bool _showOverlay = true;
  Color _color = SkinPalette.defaults['K']!;
  DrawMode _drawMode = DrawMode.pencil;
  bool _showGrid = true;
  bool _showUvTemplate = true;
  String _activeBodyPart = 'Всё';

  ui.Image? _referenceUiImage;
  img.Image? _referenceRawImage;
  double _referenceOpacity = 0.35; // ✅ авто-прозрачность 35%

  final List<_HistoryEntry> _history = [];
  final List<_HistoryEntry> _future = [];
  static const int _maxHistory = 50;

  List<List<Color?>>? _baseBeforeStroke;
  List<List<Color?>>? _overlayBeforeStroke;

  static const Color _neonRed = Color(0xFFFF003C);

  @override
  void initState() {
    super.initState();
    _initCanvas();
  }

  void _initCanvas() {
    _base = List.generate(64, (_) => List.filled(64, null));
    _overlay = List.generate(64, (_) => List.filled(64, null));
  }

  void _saveState() {
    if (_history.length >= _maxHistory) _history.removeAt(0);
    _history.add(_HistoryEntry(
      _base.map((row) => List<Color?>.from(row)).toList(),
      _overlay.map((row) => List<Color?>.from(row)).toList(),
    ));
    _future.clear();
  }

  void _undo() {
    if (_history.isEmpty) return;
    _future.add(_HistoryEntry(
      _base.map((row) => List<Color?>.from(row)).toList(),
      _overlay.map((row) => List<Color?>.from(row)).toList(),
    ));
    final entry = _history.removeLast();
    setState(() {
      _base = entry.base;
      _overlay = entry.overlay;
    });
  }

  void _redo() {
    if (_future.isEmpty) return;
    _history.add(_HistoryEntry(
      _base.map((row) => List<Color?>.from(row)).toList(),
      _overlay.map((row) => List<Color?>.from(row)).toList(),
    ));
    final entry = _future.removeLast();
    setState(() {
      _base = entry.base;
      _overlay = entry.overlay;
    });
  }

  void _startStroke() {
    _baseBeforeStroke = _base.map((row) => List<Color?>.from(row)).toList();
    _overlayBeforeStroke = _overlay.map((row) => List<Color?>.from(row)).toList();
  }

  void _endStroke() {
    if (_baseBeforeStroke != null && _overlayBeforeStroke != null) {
      bool changed = false;
      for (int y = 0; y < 64 && !changed; y++) {
        for (int x = 0; x < 64 && !changed; x++) {
          if (_base[y][x] != _baseBeforeStroke![y][x] ||
              _overlay[y][x] != _overlayBeforeStroke![y][x]) {
            changed = true;
          }
        }
      }
      if (changed) _saveState();
    }
    _baseBeforeStroke = null;
    _overlayBeforeStroke = null;
  }

  void _onPixelTouched(int x, int y) {
    final targetLayer = _showOverlay ? _overlay : _base;
    if (_drawMode == DrawMode.eraser) {
      targetLayer[y][x] = null;
    } else {
      targetLayer[y][x] = _color;
    }
    setState(() {});
  }

  void _pickColor(Color color) {
    setState(() {
      _color = color;
      _drawMode = DrawMode.pencil;
    });
  }

  void _requestFill(int startX, int startY) {
    final targetLayer = _showOverlay ? _overlay : _base;
    final targetColor = targetLayer[startY][startX];
    if (targetColor == _color) return;
    _floodFill(startX, startY, targetColor, _color, targetLayer);
    _saveState();
    setState(() {});
  }

  void _floodFill(int startX, int startY, Color? targetColor, Color fillColor, List<List<Color?>> layer) {
    if (targetColor == fillColor) return;
    const w = 64, h = 64;
    final stack = <(int, int)>[(startX, startY)];
    final visited = <String>{};
    while (stack.isNotEmpty) {
      final (x, y) = stack.removeLast();
      final key = '$x,$y';
      if (visited.contains(key)) continue;
      if (x < 0 || x >= w || y < 0 || y >= h) continue;
      if (layer[y][x] != targetColor) continue;
      visited.add(key);
      layer[y][x] = fillColor;
      stack.add((x + 1, y));
      stack.add((x - 1, y));
      stack.add((x, y + 1));
      stack.add((x, y - 1));
    }
  }

  img.Image _ensureRgba(img.Image src) {
    if (src.numChannels == 4) return src;
    final dst = img.Image(width: src.width, height: src.height, numChannels: 4);
    final srcBytes = src.getBytes();
    final dstBytes = dst.getBytes();
    int dstIdx = 0;
    final numPixels = src.width * src.height;

    if (src.numChannels == 3) {
      int srcIdx = 0;
      for (int i = 0; i < numPixels; i++) {
        dstBytes[dstIdx++] = srcBytes[srcIdx++];
        dstBytes[dstIdx++] = srcBytes[srcIdx++];
        dstBytes[dstIdx++] = srcBytes[srcIdx++];
        dstBytes[dstIdx++] = 255;
      }
    } else if (src.numChannels == 1) {
      int srcIdx = 0;
      for (int i = 0; i < numPixels; i++) {
        final v = srcBytes[srcIdx++];
        dstBytes[dstIdx++] = v;
        dstBytes[dstIdx++] = v;
        dstBytes[dstIdx++] = v;
        dstBytes[dstIdx++] = 255;
      }
    } else if (src.numChannels == 2) {
      int srcIdx = 0;
      for (int i = 0; i < numPixels; i++) {
        final v = srcBytes[srcIdx++];
        final a = srcBytes[srcIdx++];
        dstBytes[dstIdx++] = v;
        dstBytes[dstIdx++] = v;
        dstBytes[dstIdx++] = v;
        dstBytes[dstIdx++] = a;
      }
    }
    return dst;
  }

  // ✅ Загрузка референса + авто-прозрачность 35% + авто-ИИ
  Future<void> _pickReference() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;

    final bytes = await File(image.path).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return;

    final safeImage = _ensureRgba(decoded);

    ui.decodeImageFromPixels(
      safeImage.getBytes(),
      safeImage.width,
      safeImage.height,
      ui.PixelFormat.rgba8888,
      (ui.Image uiImg) {
        if (mounted) {
          setState(() {
            _referenceUiImage = uiImg;
            _referenceRawImage = safeImage;
            _referenceOpacity = 0.35; // ✅ авто-прозрачность
          });
          _runAiGeneration();
        }
      },
    );
  }

  // ✅ Семантический ИИ: кожа/волосы/одежда/акцент/тень
  Future<void> _runAiGeneration() async {
    if (_referenceRawImage == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Сначала загрузи референс')),
        );
      }
      return;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('🧠 AI анализирует референс...')),
      );
    }

    final analysis = SkinAi.analyze(_referenceRawImage!);
    final generated = SkinAi.generate(
      analysis: analysis,
      width: 64,
      height: 64,
      seed: DateTime.now().millisecondsSinceEpoch,
    );

    setState(() {
      _base = generated;
    });
    _saveState();

    if (mounted) {
      final clothHex = analysis.clothing.value.toRadixString(16).substring(2).toUpperCase();
      final hairHex = analysis.hair.value.toRadixString(16).substring(2).toUpperCase();
      final skinHex = analysis.skinTone.value.toRadixString(16).substring(2).toUpperCase();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✅ AI: одежда #$clothHex, волосы #$hairHex, кожа #$skinHex',
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void _applyNekoTemplate() {
    final t = SkinTemplates.nekoGirl();
    setState(() {
      _base = t.base;
      _overlay = t.overlay;
    });
    _saveState();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Шаблон Neko Girl применён 🐱')),
      );
    }
  }

  Future<void> _export4dManifest() async {
    final dir = await getApplicationDocumentsDirectory();
    final manifest = File('${dir.path}/neko_elements.json');
    final geometry = File('${dir.path}/geometry.json');
    await manifest.writeAsString(NekoGeometry.toJson());
    await geometry.writeAsString(NekoGeometry.toBedrockGeometry());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('4D-манифест сохранён: ${manifest.path}')),
      );
    }
  }

  Future<void> _showOpacityDialog() async {
    double opacity = _referenceOpacity;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Прозрачность референса'),
        content: StatefulBuilder(
          builder: (context, setDialogState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Slider(
                value: opacity,
                min: 0.0,
                max: 1.0,
                divisions: 10,
                label: '${(opacity * 100).round()}%',
                onChanged: (value) => setDialogState(() => opacity = value),
              ),
              Text('${(opacity * 100).round()}%'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              setState(() => _referenceOpacity = opacity);
              Navigator.pop(context);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickHex() async {
    String hex = toHex(_color).substring(1);
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ввести HEX цвет'),
        content: TextField(
          decoration: const InputDecoration(prefixText: '#', labelText: 'RRGGBB'),
          controller: TextEditingController(text: hex),
          onChanged: (v) => hex = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              try {
                setState(() {
                  _color = fromHex('#$hex');
                  _drawMode = DrawMode.pencil;
                });
              } catch (_) {}
              Navigator.pop(context);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _export() async {
    try {
      final file = await SkinExporter.export(base: _base, overlay: _showOverlay ? _overlay : null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Сохранено: ${file.path}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка: $e')),
        );
      }
    }
  }

  void _show3DPreview() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: const Color(0xFF1A1A1A),
        child: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(context).size.height * 0.8,
          child: Column(
            children: [
              AppBar(
                title: const Text('3D Превью'),
                backgroundColor: Colors.transparent,
                elevation: 0,
                foregroundColor: _neonRed,
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  'Свайпай для вращения',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
              Expanded(
                child: SkinPreview3D(base: _base, overlay: _overlay),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showBodyPartPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: bodyParts.keys.map((part) {
            final isActive = _activeBodyPart == part;
            return ListTile(
              title: Text(
                part,
                style: TextStyle(color: isActive ? _neonRed : Colors.white),
              ),
              trailing: isActive ? const Icon(Icons.check, color: _neonRed) : null,
              onTap: () {
                setState(() => _activeBodyPart = part);
                Navigator.pop(context);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  List<String>? get _allowedRegions {
    if (_activeBodyPart == 'Всё') return null;
    return bodyParts[_activeBodyPart];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Skin Editor',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        foregroundColor: _neonRed,
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            onPressed: _history.isNotEmpty ? _undo : null,
          ),
          IconButton(
            icon: const Icon(Icons.redo),
            onPressed: _future.isNotEmpty ? _redo : null,
          ),
          IconButton(
            icon: Icon(_showOverlay ? Icons.layers : Icons.layers_outlined),
            onPressed: () => setState(() => _showOverlay = !_showOverlay),
          ),
          IconButton(
            icon: Icon(_showGrid ? Icons.grid_on : Icons.grid_off),
            onPressed: () => setState(() {
              _showGrid = !_showGrid;
              if (!_showGrid) _showUvTemplate = false;
            }),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'reference': _pickReference(); break;
                case 'opacity': _showOpacityDialog(); break;
                case 'toggleRef':
                  setState(() => _referenceOpacity = _referenceOpacity > 0 ? 0.0 : 0.35);
                  break;
                case 'hex': _pickHex(); break;
                case 'preview3d': _show3DPreview(); break;
                case 'ai': _runAiGeneration(); break;
                case 'neko': _applyNekoTemplate(); break;
                case 'geo4d': _export4dManifest(); break;
                case 'export': _export(); break;
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'reference', child: Text('Загрузить референс')),
              PopupMenuItem(value: 'opacity', child: Text('Прозрачность референса')),
              PopupMenuItem(value: 'toggleRef', child: Text('Скрыть/показать референс')),
              PopupMenuItem(value: 'hex', child: Text('Ввести HEX цвет')),
              PopupMenuItem(value: 'preview3d', child: Text('3D Превью')),
              PopupMenuItem(value: 'ai', child: Text('🧠 AI генерация по референсу')),
              PopupMenuItem(value: 'neko', child: Text('🐱 Шаблон Neko Girl')),
              PopupMenuItem(value: 'geo4d', child: Text('4D-манифест (JSON)')),
              PopupMenuItem(value: 'export', child: Text('Экспорт PNG')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: const Color(0xFF1A1A1A),
            child: Row(
              children: [
                const Text(
                  'Рисую: ',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: _showBodyPartPicker,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        border: Border.all(color: _neonRed),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _activeBodyPart,
                            style: const TextStyle(color: Colors.white),
                          ),
                          const Icon(Icons.arrow_drop_down, color: _neonRed),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: PixelCanvas(
                  pixels: _showOverlay ? _overlay : _base,
                  referenceImage: _referenceUiImage,
                  referenceOpacity: _referenceOpacity,
                  showGrid: _showGrid,
                  showUvTemplate: _showUvTemplate,
                  drawMode: _drawMode,
                  allowedRegions: _allowedRegions,
                  onPixelTouched: _onPixelTouched,
                  onPicked: _pickColor,
                  onStrokeStart: _startStroke,
                  onStrokeEnd: _endStroke,
                  onFillRequested: _requestFill,
                ),
              ),
            ),
          ),
          _buildToolbar(),
          _buildPalette(),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildToolButton(
            icon: Icons.edit,
            tooltip: 'Карандаш',
            isActive: _drawMode == DrawMode.pencil,
            onTap: () => setState(() => _drawMode = DrawMode.pencil),
          ),
          _buildToolButton(
            icon: Icons.delete,
            tooltip: 'Ластик',
            isActive: _drawMode == DrawMode.eraser,
            onTap: () => setState(() => _drawMode = DrawMode.eraser),
          ),
          _buildToolButton(
            icon: Icons.colorize,
            tooltip: 'Пипетка',
            isActive: _drawMode == DrawMode.picker,
            onTap: () => setState(() => _drawMode = DrawMode.picker),
          ),
          _buildToolButton(
            icon: Icons.format_color_fill,
            tooltip: 'Заливка',
            isActive: _drawMode == DrawMode.fill,
            onTap: () => setState(() => _drawMode = DrawMode.fill),
          ),
        ],
      ),
    );
  }

  Widget _buildToolButton({
    required IconData icon,
    required String tooltip,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isActive ? _neonRed.withOpacity(0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive ? _neonRed : Colors.white24,
          width: isActive ? 2 : 1,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: _neonRed.withOpacity(0.5),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: IconButton(
        icon: Icon(icon, color: isActive ? _neonRed : Colors.white70),
        onPressed: onTap,
        tooltip: tooltip,
      ),
    );
  }

  Widget _buildPalette() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ...SkinPalette.defaults.entries.map((entry) {
              final isSelected = _color == entry.value && _drawMode == DrawMode.pencil;
              return GestureDetector(
                onTap: () => setState(() {
                  _color = entry.value;
                  _drawMode = DrawMode.pencil;
                }),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: entry.value,
                    border: Border.all(
                      color: isSelected ? _neonRed : Colors.grey.shade700,
                      width: isSelected ? 3 : 1,
                    ),
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: _neonRed.withOpacity(0.6),
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, color: Colors.white, size: 20)
                      : null,
                ),
              );
            }).toList(),
            IconButton(
              icon: const Icon(Icons.tag, color: _neonRed),
              onPressed: _pickHex,
              tooltip: 'Ввести HEX',
            ),
          ],
        ),
      ),
    );
  }
}