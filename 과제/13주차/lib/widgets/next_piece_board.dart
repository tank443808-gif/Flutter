import 'package:flutter/material.dart';

import '../models/tetris_game.dart';
import 'tetris_board.dart';

/// Renders a mini preview box for the upcoming tetromino piece.
class NextPieceBoard extends StatelessWidget {
  /// Creates a preview widget for [type].
  const NextPieceBoard({super.key, required this.type});

  /// The next tetromino type.
  final TetrominoType type;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 90,
      height: 90,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF101018),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF33334D), width: 2),
      ),
      child: CustomPaint(painter: _NextPiecePainter(type: type)),
    );
  }
}

class _NextPiecePainter extends CustomPainter {
  _NextPiecePainter({required this.type});

  final TetrominoType type;

  @override
  void paint(Canvas canvas, Size size) {
    // 4x4 mini preview coordinates
    const previewGridSize = 4;
    final cellSize = size.width / previewGridSize;

    final piece = TetrisPiece(type: type, x: 0, y: 0);
    final offsets = piece.shapeOffsets;

    // Calculate bounding box to center the piece
    var minX = 4;
    var maxX = 0;
    var minY = 4;
    var maxY = 0;

    for (final pt in offsets) {
      if (pt.x < minX) minX = pt.x;
      if (pt.x > maxX) maxX = pt.x;
      if (pt.y < minY) minY = pt.y;
      if (pt.y > maxY) maxY = pt.y;
    }

    final pieceWidth = (maxX - minX + 1) * cellSize;
    final pieceHeight = (maxY - minY + 1) * cellSize;
    final offsetX = (size.width - pieceWidth) / 2 - minX * cellSize;
    final offsetY = (size.height - pieceHeight) / 2 - minY * cellSize;

    final color = tetrominoColors[type]!;

    for (final pt in offsets) {
      final rect = Rect.fromLTWH(
        offsetX + pt.x * cellSize + 1,
        offsetY + pt.y * cellSize + 1,
        cellSize - 2,
        cellSize - 2,
      );

      final paint = Paint()..color = color;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        paint,
      );

      // Light bevel
      final highlightPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawLine(rect.topLeft, rect.topRight, highlightPaint);
      canvas.drawLine(rect.topLeft, rect.bottomLeft, highlightPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _NextPiecePainter oldDelegate) =>
      oldDelegate.type != type;
}
