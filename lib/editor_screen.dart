import 'package:flutter/material.dart';
import 'palette.dart';
import 'pixel_canvas.dart';
import 'skin_exporter.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  static const int size = 64;
  late List<Color?> _base;
  late List<Color?> _overlay;
  bool _showOverlay = false;
  Color _color = SkinPalette.defaults['K']!;
  bool _eraser = false;
  bool _picker = false;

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
            icon: Icon(_showOverlay ? Icons.layers : Icons.layers_outlined),
            tooltip: 'Слой Overlay',
            onPressed: () => setState(() => _showOverlay = !_showOverlay),
          ),
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _export,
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
                  onPixelChanged: _setPixel,
                  onPicked: (c) => setState(() => _color = c),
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
          icon: Icon(
            Icons.brush,
            color: _eraser || _picker ? null : Colors.red,
          ),
          onPressed: () => setState(() {
            _eraser = false;
            _picker = false;
          }),
        ),
        IconButton(
          icon: Icon(
            Icons.cleaning_services,
            color: _eraser ? Colors.red : null,
          ),
          onPressed: () => setState(() {
            _eraser = true;
            _picker = false;
          }),
        ),
        IconButton(
          icon: Icon(
            Icons.colorize,
            color: _picker ? Colors.red : null,
          ),
          onPressed: () => setState(() {
            _picker = true;
            _eraser = false;
          }),
        ),
        IconButton(
          icon: const Icon(Icons.tag),
          onPressed: _pickHex,
        ),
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