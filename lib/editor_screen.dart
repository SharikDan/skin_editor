import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'palette.dart';
import 'pixel_canvas.dart';
import 'skin_exporter.dart';

class _HistoryEntry {
  final List<Color?> base;
  final List<Color?> overlay;
  _HistoryEntry(this.base, this.overlay);
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  static const int size = 64;
  static const int maxHistory = 50;

  late List<Color?> _base;
  late List<Color?> _overlay;
  bool _showOverlay = false;
  Color _color = SkinPalette.defaults['K']!;
  bool _eraser = false;
  bool _picker = false;

  final List<_HistoryEntry> _history = [];
  final List<_HistoryEntry> _future = [];
  List<Color?>? _baseBeforeStroke;
  List<Color?>? _overlayBeforeStroke;
  bool _strokeChanged = false;

  ui.Image? _referenceImage;
  double _referenceOpacity = 0.5;
  bool _showReference = false;
  bool _showUvTemplate = false;

  @override
  void initState() {
    super.initState();
    _base = List<Color?>.filled(size * size, null);
    _overlay = List<Color?>.filled(size * size, null);
  }

  List<Color?> get _current => _showOverlay ? _overlay : _base;

  void _setPixel(int i, Color? c) {
    setState(() {
      if (_showOverlay) {
        _overlay[i] = c;
      } else {
        _base[i] = c;
      }
      _strokeChanged = true;
    });
  }

  void _onStrokeStart() {
    _baseBeforeStroke = List.from(_base);
    _overlayBeforeStroke = List.from(_overlay);
    _strokeChanged = false;
  }

  void _onStrokeEnd() {
    if (_baseBeforeStroke != null && _strokeChanged) {
      _history.add(_HistoryEntry(_baseBeforeStroke!, _overlayBeforeStroke!));
      _future.clear();
      if (_history.length > maxHistory) _history.removeAt(0);
    }
    _baseBeforeStroke = null;
    _overlayBeforeStroke = null;
    _strokeChanged = false;
  }

  void _undo() {
    if (_history.isEmpty) return;
    _future.add(_HistoryEntry(List.from(_base), List.from(_overlay)));
    final h = _history.removeLast();
    setState(() {
      _base = h.base;
      _overlay = h.overlay;
    });
  }

  void _redo() {
    if (_future.isEmpty) return;
    _history.add(_HistoryEntry(List.from(_base), List.from(_overlay)));
    final f = _future.removeLast();
    setState(() {
      _base = f.base;
      _overlay = f.overlay;
    });
  }

  Future<void> _pickHex() async {
    final controller = TextEditingController(text: SkinPalette.toHex(_color));
    final result = await showDialog<Color>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('HEX цвет'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: '#RRGGBB'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              final c = SkinPalette.fromHex(controller.text);
              Navigator.pop(context, c);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (result != null) setState(() => _color = result);
  }

  Future<void> _pickReference() async {
    final picker = ImagePicker();
    final x = await picker.pickImage(source: ImageSource.gallery);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    setState(() {
      _referenceImage = frame.image;
      _showReference = true;
    });
  }

  void _showOpacityDialog() {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Прозрачность референса'),
          content: Slider(
            value: _referenceOpacity,
            min: 0.1,
            max: 1.0,
            divisions: 9,
            label: '${(_referenceOpacity * 100).round()}%',
            onChanged: (v) {
              setDialogState(() => _referenceOpacity = v);
              setState(() {});
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _export() async {
    final file = await SkinExporter.export(base: _base, overlay: _overlay);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Сохранено: ${file.path}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Skin Editor 64×64'),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: 'Undo',
            onPressed: _history.isEmpty ? null : _undo,
          ),
          IconButton(
            icon: const Icon(Icons.redo),
            tooltip: 'Redo',
            onPressed: _future.isEmpty ? null : _redo,
          ),
          IconButton(
            icon: Icon(_showOverlay ? Icons.layers : Icons.layers_outlined),
            tooltip: 'Overlay слой',
            onPressed: () => setState(() => _showOverlay = !_showOverlay),
          ),
          IconButton(
            icon: Icon(_showUvTemplate ? Icons.grid_on : Icons.grid_off),
            tooltip: 'UV-шаблон',
            onPressed: () => setState(() => _showUvTemplate = !_showUvTemplate),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (v) async {
              switch (v) {
                case 'ref':
                  await _pickReference();
                  break;
                case 'toggle_ref':
                  setState(() => _showReference = !_showReference);
                  break;
                case 'ref_opacity':
                  _showOpacityDialog();
                  break;
                case 'export':
                  await _export();
                  break;
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'ref',
                child: Text('Загрузить референс'),
              ),
              if (_referenceImage != null) ...[
                PopupMenuItem(
                  value: 'toggle_ref',
                  child: Text(_showReference
                      ? 'Скрыть референс'
                      : 'Показать референс'),
                ),
                const PopupMenuItem(
                  value: 'ref_opacity',
                  child: Text('Прозрачность референса'),
                ),
              ],
              const PopupMenuItem(value: 'export', child: Text('Экспорт PNG')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: AspectRatio(
                aspectRatio: 1,
                child: PixelCanvas(
                  size: size,
                  pixels: _current,
                  currentColor: _color,
                  eraser: _eraser,
                  picker: _picker,
                  referenceImage: _showReference ? _referenceImage : null,
                  referenceOpacity: _referenceOpacity,
                  showUvTemplate: _showUvTemplate,
                  onPixelChanged: _setPixel,
                  onPicked: (c) => setState(() => _color = c),
                  onStrokeStart: _onStrokeStart,
                  onStrokeEnd: _onStrokeEnd,
                ),
              ),
            ),
          ),
          _toolbar(),
          _paletteBar(),
        ],
      ),
    );
  }

  Widget _toolbar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: Icon(Icons.brush, color: _eraser || _picker ? null : Colors.red),
          onPressed: () => setState(() {
            _eraser = false;
            _picker = false;
          }),
        ),
        IconButton(
          icon: Icon(Icons.cleaning_services, color: _eraser ? Colors.red : null),
          onPressed: () => setState(() {
            _eraser = true;
            _picker = false;
          }),
        ),
        IconButton(
          icon: Icon(Icons.colorize, color: _picker ? Colors.red : null),
          onPressed: () => setState(() {
            _picker = true;
            _eraser = false;
          }),
        ),
        IconButton(icon: const Icon(Icons.tag), onPressed: _pickHex),
      ],
    );
  }

  Widget _paletteBar() {
    final entries = SkinPalette.defaults.entries.toList();
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: entries.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final e = entries[i];
          final selected = _color.value == e.value.value;
          return GestureDetector(
            onTap: () => setState(() => _color = e.value),
            child: Container(
              width: 48,
              decoration: BoxDecoration(
                color: e.value,
                border: Border.all(
                  color: selected ? Colors.white : Colors.black54,
                  width: selected ? 3 : 1,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.bottomCenter,
              child: Text(
                e.key,
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          );
        },
      ),
    );
  }
}