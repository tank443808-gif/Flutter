import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/tetris_game.dart';
import '../widgets/next_piece_board.dart';
import '../widgets/tetris_board.dart';

/// The main playable screen for Tetris.
class GameScreen extends StatefulWidget {
  /// Creates the game screen.
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late TetrisGame _game;
  Timer? _timer;
  int _currentLevel = 1;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _game = TetrisGame();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  Duration _getSpeedDuration(int level) {
    final ms = math.max(120, 750 - (level - 1) * 65);
    return Duration(milliseconds: ms);
  }

  void _startTimer() {
    _timer?.cancel();
    _currentLevel = _game.level;
    _timer = Timer.periodic(_getSpeedDuration(_currentLevel), (_) {
      if (!mounted) {
        return;
      }
      if (!_game.isOver && !_game.isPaused) {
        setState(() {
          _game.tick();
          if (_game.level != _currentLevel) {
            _startTimer();
          }
        });
      }
    });
  }

  void _restart() {
    setState(() {
      _game.restart();
      _startTimer();
    });
  }

  void _onKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return;
    }

    setState(() {
      switch (event.logicalKey) {
        case LogicalKeyboardKey.arrowLeft:
        case LogicalKeyboardKey.keyA:
          _game.moveLeft();
        case LogicalKeyboardKey.arrowRight:
        case LogicalKeyboardKey.keyD:
          _game.moveRight();
        case LogicalKeyboardKey.arrowUp:
        case LogicalKeyboardKey.keyW:
        case LogicalKeyboardKey.keyX:
          _game.rotate();
        case LogicalKeyboardKey.arrowDown:
        case LogicalKeyboardKey.keyS:
          _game.softDrop();
        case LogicalKeyboardKey.space:
          _game.hardDrop();
        case LogicalKeyboardKey.keyP:
          _game.togglePause();
        case LogicalKeyboardKey.keyR:
          _restart();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A12),
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.videogame_asset_rounded, color: Color(0xFF00E5FF)),
            SizedBox(width: 8),
            Text(
              'TETRIS',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
                color: Colors.white,
              ),
            ),
          ],
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF12121E),
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(
              _game.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: Colors.white70,
            ),
            tooltip: _game.isPaused ? '재개' : '일시정지',
            onPressed: () => setState(_game.togglePause),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            tooltip: '다시 시작',
            onPressed: _restart,
          ),
        ],
      ),
      body: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKeyEvent,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 550;
              return isWide ? _buildWideLayout() : _buildNarrowLayout();
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWideLayout() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Left: Next piece & Score
            SizedBox(
              width: 140,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildNextPieceCard(),
                  const SizedBox(height: 20),
                  _buildScoreCard(),
                ],
              ),
            ),
            const SizedBox(width: 24),

            // Center: Tetris Board
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 600),
                child: TetrisBoard(game: _game, onRestart: _restart),
              ),
            ),
            const SizedBox(width: 24),

            // Right: Controls / Instructions
            SizedBox(
              width: 180,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildInstructionsCard(),
                  const SizedBox(height: 24),
                  _buildDpadControls(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNarrowLayout() {
    return Column(
      children: [
        // Top stats bar & Next piece preview
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildCompactStat('SCORE', '${_game.score}'),
              _buildCompactStat('LEVEL', '${_game.level}'),
              _buildCompactStat('LINES', '${_game.lines}'),
              NextPieceBoard(type: _game.nextPiece),
            ],
          ),
        ),

        // Tetris Board
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TetrisBoard(game: _game, onRestart: _restart),
            ),
          ),
        ),

        // Bottom Controls for mobile / touch
        _buildBottomTouchControls(),
      ],
    );
  }

  Widget _buildNextPieceCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF141422),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2E2E44)),
      ),
      child: Column(
        children: [
          const Text(
            'NEXT',
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          NextPieceBoard(type: _game.nextPiece),
        ],
      ),
    );
  }

  Widget _buildScoreCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF141422),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2E2E44)),
      ),
      child: Column(
        children: [
          _buildStatRow('SCORE', '${_game.score}', const Color(0xFFFFD600)),
          const Divider(color: Colors.white12, height: 16),
          _buildStatRow('LEVEL', '${_game.level}', const Color(0xFF00E5FF)),
          const Divider(color: Colors.white12, height: 16),
          _buildStatRow('LINES', '${_game.lines}', const Color(0xFF00E676)),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.w900,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }

  Widget _buildCompactStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF141422),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF2E2E44)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFFFFD600),
              fontSize: 15,
              fontWeight: FontWeight.w900,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructionsCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF141422),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2E2E44)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'KEYBOARD CONTROLS',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          SizedBox(height: 8),
          Text(
            '◀ / ▶ : 이동',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
          Text(
            '▲ / X : 회전',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
          Text(
            '▼ : 소프트 드롭',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
          Text(
            'Space : 하드 드롭',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
          Text(
            'P : 일시정지',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomTouchControls() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildControlButton(
            icon: Icons.arrow_back_rounded,
            onPressed: () => setState(() => _game.moveLeft()),
            tooltip: '왼쪽',
          ),
          _buildControlButton(
            icon: Icons.arrow_forward_rounded,
            onPressed: () => setState(() => _game.moveRight()),
            tooltip: '오른쪽',
          ),
          _buildControlButton(
            icon: Icons.rotate_right_rounded,
            onPressed: () => setState(() => _game.rotate()),
            tooltip: '회전',
            accent: true,
          ),
          _buildControlButton(
            icon: Icons.arrow_downward_rounded,
            onPressed: () => setState(() => _game.softDrop()),
            tooltip: '소프트 드롭',
          ),
          _buildControlButton(
            icon: Icons.keyboard_double_arrow_down_rounded,
            onPressed: () => setState(() => _game.hardDrop()),
            tooltip: '하드 드롭',
            color: const Color(0xFFFF5252),
          ),
        ],
      ),
    );
  }

  Widget _buildDpadControls() {
    return Column(
      children: [
        _buildControlButton(
          icon: Icons.rotate_right_rounded,
          onPressed: () => setState(() => _game.rotate()),
          tooltip: '회전',
          accent: true,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildControlButton(
              icon: Icons.arrow_back_rounded,
              onPressed: () => setState(() => _game.moveLeft()),
              tooltip: '왼쪽',
            ),
            const SizedBox(width: 8),
            _buildControlButton(
              icon: Icons.arrow_downward_rounded,
              onPressed: () => setState(() => _game.softDrop()),
              tooltip: '소프트 드롭',
            ),
            const SizedBox(width: 8),
            _buildControlButton(
              icon: Icons.arrow_forward_rounded,
              onPressed: () => setState(() => _game.moveRight()),
              tooltip: '오른쪽',
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildControlButton(
          icon: Icons.keyboard_double_arrow_down_rounded,
          onPressed: () => setState(() => _game.hardDrop()),
          tooltip: '하드 드롭',
          color: const Color(0xFFFF5252),
        ),
      ],
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required VoidCallback onPressed,
    required String tooltip,
    bool accent = false,
    Color? color,
  }) {
    final btnColor =
        color ?? (accent ? const Color(0xFF00E5FF) : Colors.white70);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xFF1E1E30),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: btnColor.withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
            child: Icon(icon, color: btnColor, size: 28),
          ),
        ),
      ),
    );
  }
}
