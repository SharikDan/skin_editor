import 'package:flutter/material.dart';
import 'editor_screen.dart';

void main() {
  runApp(const SkinEditorApp());
}

class SkinEditorApp extends StatelessWidget {
  const SkinEditorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Skin Editor',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
      ),
      home: const EditorScreen(),
    );
  }
}