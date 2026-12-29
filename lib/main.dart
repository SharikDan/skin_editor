import 'package:flutter/material.dart';
import 'editor_screen.dart';

void main() {
  runApp(const SkinEditorApp());
}

class SkinEditorApp extends StatelessWidget {
  const SkinEditorApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Фирменный неоновый красный цвет
    const neonRed = Color(0xFFFF003C);

    return MaterialApp(
      title: 'Skin Editor',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: neonRed,
          brightness: Brightness.dark,
        ).copyWith(
          // Глубокий тёмный фон для контраста с неоном
          surface: const Color(0xFF0A0A0A),
          surfaceContainerHighest: const Color(0xFF1A1A1A),
          primary: neonRed,
          onPrimary: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
          backgroundColor: Color(0xFF0A0A0A),
          foregroundColor: Colors.white,
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: Color(0xFF1A1A1A),
          surfaceTintColor: Colors.transparent,
        ),
      ),
      home: const EditorScreen(),
    );
  }
}