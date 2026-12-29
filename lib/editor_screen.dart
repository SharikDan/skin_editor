import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'palette.dart';
import 'pixel_canvas.dart';
import 'skin_exporter.dart';

class _HistoryEntry {
  final List<List<Color?>> base;
  final List<List<Color?>> overlay;

  _HistoryEntry(this.base, this.overlay);

  _HistoryEntry copy() {
    return _HistoryEntry(
      base.map((row) => List<Color?>.from(row)).toList(),
      overlay.map((row) => List<Color?>.from(row)).toList(),
    );
  }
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
  bool _eraser = false;
  bool _picker = false;
  bool _fill = false;
  bool _showGrid = true;
  bool _showUvTemplate = true;

  ui.Image? _referenceUiImage;
  double _referenceOpacity = 0.5;

  final List<_HistoryEntry> _history = [];
  final List<_HistoryEntry> _future = [];
  static const int _maxHistory = 50;

  List<List<Color?>>? _baseBeforeStroke;
  List<List<Color?>>? _overlayBeforeStroke;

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
    if (_history.length >= _maxHistory) {
      _history.removeAt(0);
    }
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
    _base = entry.base;
    _overlay = entry.overlay;
    setState(() {});
  }

  void _redo() {
    if (_future.isEmpty) return;
    _history.add(_HistoryEntry(
      _base.map((row) => List<Color?>.from(row)).toList(),
      _overlay.map((row) => List<Color?>.from(row)).toList(),
    ));
    final entry = _future.removeLast();
    _base = entry.base;
    _overlay = entry.overlay;
    setState(() {});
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
      if (changed) {
        _saveState();
      }
    }
    _baseBeforeStroke = null;
    _overlayBeforeStroke = null;
  }

  void _drawPixel(int x, int y, Color color) {
    final targetLayer = _showOverlay ? _overlay : _base;
    
    if (_eraser) {
      targetLayer[y][x] = null;
    } else {
      targetLayer[y][x] = color;
    }
    setState(() {});
  }

  void _pickColor(Color color) {
    if (!_picker) return;
    setState(() {
      _color = color;
      _eraser = false;
      _picker = false;
      _fill = false;
    });
  }

  void _requestFill(int startX, int startY) {
    if (!_fill) return;
    
    final targetLayer = _showOverlay ? _overlay : _base;
    final targetColor = targetLayer[startY][startX];
    
    if (targetColor == _color) return;
    
    _floodFill(startX, startY, targetColor, _color, targetLayer);
    _saveState();
    setState(() {});
  }

  void _floodFill(int startX, int startY, Color? targetColor, Color fillColor, List<List<Color?>> layer) {
    if (targetColor == fillColor) return;
    
    final width = 64;
    final height = 64;
    final stack = <(int, int)>[(startX, startY)];
    final visited = Set<String>();
    
    while (stack.isNotEmpty) {
      final (x, y) = stack.removeLast();
      final key = '$x,$y';
      
      if (visited.contains(key)) continue;
      if (x < 0 || x >= width || y < 0 || y >= height) continue;
      
      final currentColor = layer[y][x];
      if (currentColor != targetColor) continue;
      
      visited.add(key);
      layer[y][x] = fillColor;
      
      stack.add((x + 1, y));
      stack.add((x - 1, y));
      stack.add((x, y + 1));
      stack.add((x, y - 1));
    }
  }

  Future<void> _pickReference() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      final bytes = await File(image.path).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded != null) {
        final resized = img.copyResize(decoded, width: 64, height: 64);
        
        // Корректная асинхронная конвертация img.Image в ui.Image
        ui.decodeImageFromPixels(
          resized.getBytes(),
          resized.width,
          resized.height,
          ui.PixelFormat.rgba8888,
          (ui.Image uiImg) {
            if (mounted) {
              setState(() {
                _referenceUiImage = uiImg;
              });
            }
          },
        );
      }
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
                min: 0.1,
                max: 1.0,
                divisions: 9,
                label: '${(opacity * 100).round()}%',
                onChanged: (value) {
                  setDialogState(() {
                    opacity = value;
                  });
                },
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
              setState(() {
                _referenceOpacity = opacity;
              });
              Navigator.pop(context);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickHex() async {
    String hex = toHex(_color);
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ввести HEX цвет'),
        content: TextField(
          decoration: const InputDecoration(
            labelText: '#RRGGBB',
            prefixText: '#',
          ),
          controller: TextEditingController(text: hex.substring(1)),
          onChanged: (value) {
            hex = '#$value';
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              try {
                final newColor = fromHex(hex);
                setState(() {
                  _color = newColor;
                  _eraser = false;
                  _picker = false;
                  _fill = false;
                });
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Неверный формат HEX')),
                  );
                }
              }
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
          SnackBar(content: Text('Скин сохранен: ${file.path}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка экспорта: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Skin Editor'),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            onPressed: _history.isNotEmpty ? _undo : null,
            tooltip: 'Undo',
          ),
          IconButton(
            icon: const Icon(Icons.redo),
            onPressed: _future.isNotEmpty ? _redo : null,
            tooltip: 'Redo',
          ),
          IconButton(
            icon: Icon(_showOverlay ? Icons.layers : Icons.layers_outlined),
            onPressed: () {
              setState(() {
                _showOverlay = !_showOverlay;
              });
            },
            tooltip: 'Переключить слой',
          ),
          IconButton(
            icon: Icon(_showGrid ? Icons.grid_on : Icons.grid_off),
            onPressed: () {
              setState(() {
                _showGrid = !_showGrid;
                if (!_showGrid) _showUvTemplate = false;
              });
            },
            tooltip: 'Сетка',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'reference':
                  _pickReference();
                  break;
                case 'opacity':
                  _showOpacityDialog();
                  break;
                case 'hex':
                  _pickHex();
                  break;
                case 'export':
                  _export();
                  break;
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'reference', child: Text('Загрузить референс')),
              PopupMenuItem(value: 'opacity', child: Text('Прозрачность референса')),
              PopupMenuItem(value: 'hex', child: Text('Ввести HEX цвет')),
              PopupMenuItem(value: 'export', child: Text('Экспорт PNG')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: PixelCanvas(
                  pixels: _showOverlay ? _overlay : _base,
                  referenceImage: _referenceUiImage, // Передаём ui.Image?
                  referenceOpacity: _referenceOpacity,
                  showGrid: _showGrid,
                  showUvTemplate: _showUvTemplate,
                  onPixelChanged: _drawPixel,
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
          IconButton(
            icon: Icon(Icons.edit, color: !_eraser && !_picker && !_fill ? Colors.blue : null),
            onPressed: () {
              setState(() {
                _eraser = false;
                _picker = false;
                _fill = false;
              });
            },
            tooltip: 'Карандаш',
          ),
          IconButton(
            icon: Icon(Icons.delete, color: _eraser ? Colors.blue : null),
            onPressed: () {
              setState(() {
                _eraser = true;
                _picker = false;
                _fill = false;
              });
            },
            tooltip: 'Ластик',
          ),
          IconButton(
            icon: Icon(Icons.colorize, color: _picker ? Colors.blue : null),
            onPressed: () {
              setState(() {
                _picker = true;
                _eraser = false;
                _fill = false;
              });
            },
            tooltip: 'Пипетка',
          ),
          IconButton(
            icon: Icon(Icons.format_color_fill, color: _fill ? Colors.blue : null),
            onPressed: () {
              setState(() {
                _fill = true;
                _eraser = false;
                _picker = false;
              });
            },
            tooltip: 'Заливка',
          ),
        ],
      ),
    );
  }

  Widget _buildPalette() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ...SkinPalette.defaults.entries.map((entry) {
              final isSelected = _color == entry.value && !_eraser && !_picker && !_fill;
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _color = entry.value;
                    _eraser = false;
                    _picker = false;
                    _fill = false;
                  });
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: entry.value,
                    border: Border.all(
                      color: isSelected ? Colors.blue : Colors.grey,
                      width: isSelected ? 3 : 1,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, color: Colors.white, size: 20)
                      : null,
                ),
              );
            }).toList(),
            IconButton(
              icon: const Icon(Icons.tag),
              onPressed: _pickHex,
              tooltip: 'Ввести HEX',
            ),
          ],
        ),
      ),
    );
  }
}