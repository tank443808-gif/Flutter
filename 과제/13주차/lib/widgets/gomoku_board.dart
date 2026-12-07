import 'package:flutter/material.dart';

import '../models/gomoku_game.dart';

/// A square board that shows [game] and reports taps.
class GomokuBoard extends StatelessWidget {
  /// Creates a board for [game].
  const GomokuBoard({super.key, required this.game, required this.onTap});

  /// The game to show.
  final GomokuGame game;

  /// Called with the row and column nearest to a tap.
  final void Function(int row, int column) onTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cell = constraints.maxWidth / GomokuGame.size;
          return GestureDetector(
            onTapUp: (details) => onTap(
              details.localPosition.dy ~/ cell,
              details.localPosition.dx ~/ cell,
            ),
            child: CustomPaint(
              size: Size.square(constraints.maxWidth),
              painter: _BoardPainter(game),
            ),
          );
        },
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  const _BoardPainter(this.game);

  final GomokuGame game;

  @override
  void paint(Canvas canvas, Size size) {
    const count = GomokuGame.size;
    final cell = size.width / count;
    Offset center(int row, int column) =>
        Offset((column + 0.5) * cell, (row + 0.5) * cell);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFDDB36A),
    );
    final line = Paint()
      ..color = Colors.black87
      ..strokeWidth = 1;
    for (var i = 0; i < count; i++) {
      canvas.drawLine(center(i, 0), center(i, count - 1), line);
      canvas.drawLine(center(0, i), center(count - 1, i), line);
    }
    for (final (row, column) in const [
      (3, 3),
      (3, 11),
      (7, 7),
      (11, 3),
      (11, 11),
    ]) {
      canvas.drawCircle(center(row, column), cell * 0.1, line);
    }

    for (var row = 0; row < count; row++) {
      for (var column = 0; column < count; column++) {
        final stone = game.stoneAt(row, column);
        if (stone == null) {
          continue;
        }
        final position = center(row, column);
        canvas.drawCircle(
          position,
          cell * 0.43,
          Paint()..color = stone == Stone.black ? Colors.black : Colors.white,
        );
        canvas.drawCircle(
          position,
          cell * 0.43,
          Paint()
            ..color = Colors.black54
            ..style = PaintingStyle.stroke,
        );
      }
    }
    if (game.lastMove case (final row, final column)) {
      canvas.drawCircle(
        center(row, column),
        cell * 0.12,
        Paint()..color = Colors.red,
      );
    }
  }

  // The game is mutable, so an old painter cannot be compared with a new one.
  @override
  bool shouldRepaint(_BoardPainter oldDelegate) => true;
}
