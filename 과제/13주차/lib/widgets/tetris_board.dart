import 'package:flutter/material.dart';

import '../models/tetris_game.dart';

/// The visual color configuration for each tetromino.
const Map<TetrominoType, Color> tetrominoColors = {
  TetrominoType.i: Color(0xFF00E5FF), // Cyan
  TetrominoType.j: Color(0xFF2979FF), // Blue
  TetrominoType.l: Color(0xFFFF9100), // Orange
  TetrominoType.o: Color(0xFFFFD600), // Yellow
  TetrominoType.s: Color(0xFF00E676), // Green
  TetrominoType.t: Color(0xFFD500F9), // Purple
  TetrominoType.z: Color(0xFFFF1744), // Red
};

/// Renders the 10x20 Tetris playing grid, falling piece, and ghost piece.
class TetrisBoard extends StatelessWidget {
  /// Creates a board widget for [game].
  const TetrisBoard({super.key, required this.game, required this.onRestart});

  /// The active game model.
  final TetrisGame game;

  /// Callback when the player taps restart on game over.
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: TetrisGame.colCount / TetrisGame.rowCount,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF101018),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF33334D), width: 3),
          boxShadow: const [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Stack(
            children: [
              // Grid lines and blocks
              CustomPaint(
                painter: _BoardPainter(game: game),
                size: Size.infinite,
              ),

              // Game Over overlay
              if (game.isOver)
                _buildOverlay(
                  title: 'GAME OVER',
                  subtitle: '점수: ${game.score}',
                  buttonText: '다시 시작',
                  onButtonPressed: onRestart,
                  accentColor: Colors.redAccent,
                ),

              // Paused overlay
              if (game.isPaused && !game.isOver)
                _buildOverlay(
                  title: 'PAUSED',
                  subtitle: '게임이 일시정지되었습니다',
                  buttonText: '계속하기',
                  onButtonPressed: game.togglePause,
                  accentColor: Colors.amberAccent,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverlay({
    required String title,
    required String subtitle,
    required String buttonText,
    required VoidCallback onButtonPressed,
    required Color accentColor,
  }) {
    return Container(
      color: Colors.black.withValues(alpha: 0.82),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: TextStyle(
              color: accentColor,
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: onButtonPressed,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              buttonText,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({required this.game});

  final TetrisGame game;

  @override
  void paint(Canvas canvas, Size size) {
    final cellWidth = size.width / TetrisGame.colCount;
    final cellHeight = size.height / TetrisGame.rowCount;

    // 1. Draw subtle grid background
    final gridPaint = Paint()
      ..color = const Color(0xFF1E1E2C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;

    for (var r = 0; r <= TetrisGame.rowCount; r++) {
      final y = r * cellHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (var c = 0; c <= TetrisGame.colCount; c++) {
      final x = c * cellWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    // 2. Draw placed blocks on the board
    for (var r = 0; r < TetrisGame.rowCount; r++) {
      for (var c = 0; c < TetrisGame.colCount; c++) {
        final type = game.board[r][c];
        if (type != null) {
          _drawBlock(
            canvas,
            c,
            r,
            cellWidth,
            cellHeight,
            tetrominoColors[type]!,
          );
        }
      }
    }

    if (game.isOver) {
      return;
    }

    // 3. Draw Ghost Piece (Landing projection)
    final ghostY = game.getGhostY();
    final pieceColor = tetrominoColors[game.currentPiece.type]!;
    for (final offset in game.currentPiece.shapeOffsets) {
      final gx = game.currentPiece.x + offset.x;
      final gy = ghostY + offset.y;
      if (gy >= 0 &&
          gy < TetrisGame.rowCount &&
          gx >= 0 &&
          gx < TetrisGame.colCount) {
        _drawGhostBlock(canvas, gx, gy, cellWidth, cellHeight, pieceColor);
      }
    }

    // 4. Draw Current Active Piece
    for (final point in game.currentPiece.occupiedPoints) {
      if (point.y >= 0 &&
          point.y < TetrisGame.rowCount &&
          point.x >= 0 &&
          point.x < TetrisGame.colCount) {
        _drawBlock(canvas, point.x, point.y, cellWidth, cellHeight, pieceColor);
      }
    }
  }

  void _drawBlock(
    Canvas canvas,
    int col,
    int row,
    double cellW,
    double cellH,
    Color color,
  ) {
    final rect = Rect.fromLTWH(
      col * cellW + 1,
      row * cellH + 1,
      cellW - 2,
      cellH - 2,
    );

    // Block base
    final paint = Paint()..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      paint,
    );

    // Bevel highlights (Top & Left highlight, Bottom & Right shadow)
    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawLine(rect.topLeft, rect.topRight, highlightPaint);
    canvas.drawLine(rect.topLeft, rect.bottomLeft, highlightPaint);

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawLine(rect.bottomLeft, rect.bottomRight, shadowPaint);
    canvas.drawLine(rect.topRight, rect.bottomRight, shadowPaint);
  }

  void _drawGhostBlock(
    Canvas canvas,
    int col,
    int row,
    double cellW,
    double cellH,
    Color color,
  ) {
    final rect = Rect.fromLTWH(
      col * cellW + 1.5,
      row * cellH + 1.5,
      cellW - 3,
      cellH - 3,
    );

    final borderPaint = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      borderPaint,
    );

    final fillPaint = Paint()..color = color.withValues(alpha: 0.12);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}
