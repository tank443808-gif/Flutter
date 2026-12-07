import 'package:flutter/material.dart';

import 'screens/game_screen.dart';

void main() {
  runApp(const MainApp());
}

/// The root of the Tetris app.
class MainApp extends StatelessWidget {
  /// Creates the app.
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '테트리스',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0A12),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00E5FF),
          brightness: Brightness.dark,
        ),
      ),
      home: const GameScreen(),
    );
  }
}
