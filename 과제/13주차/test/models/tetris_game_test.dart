import 'package:flutter_test/flutter_test.dart';
import 'package:week13_app/models/tetris_game.dart';

void main() {
  group('TetrisGame', () {
    late TetrisGame game;

    setUp(() {
      game = TetrisGame();
    });

    test('initializes with default values', () {
      expect(game.score, 0);
      expect(game.lines, 0);
      expect(game.level, 1);
      expect(game.isOver, isFalse);
      expect(game.isPaused, isFalse);
      expect(game.board.length, TetrisGame.rowCount);
      expect(game.board.first.length, TetrisGame.colCount);
      expect(game.currentPiece, isNotNull);
      expect(game.nextPiece, isNotNull);
    });

    test('can toggle pause', () {
      game.togglePause();
      expect(game.isPaused, isTrue);

      // Actions are disabled while paused
      expect(game.moveLeft(), isFalse);
      expect(game.moveRight(), isFalse);
      expect(game.rotate(), isFalse);
      expect(game.softDrop(), isFalse);

      game.togglePause();
      expect(game.isPaused, isFalse);
    });

    test('moves left and right within board boundaries', () {
      final initialX = game.currentPiece.x;

      final movedLeft = game.moveLeft();
      if (movedLeft) {
        expect(game.currentPiece.x, initialX - 1);
      }

      // Repeatedly moving left should eventually stop at boundary
      for (var i = 0; i < 15; i++) {
        game.moveLeft();
      }
      for (final point in game.currentPiece.occupiedPoints) {
        expect(point.x, greaterThanOrEqualTo(0));
      }

      // Moving right towards the other boundary
      for (var i = 0; i < 20; i++) {
        game.moveRight();
      }
      for (final point in game.currentPiece.occupiedPoints) {
        expect(point.x, lessThan(TetrisGame.colCount));
      }
    });

    test('rotates piece', () {
      final initialRotation = game.currentPiece.rotation;
      final rotated = game.rotate();
      if (rotated) {
        expect(game.currentPiece.rotation, (initialRotation + 1) % 4);
      }
    });

    test('soft drop moves piece down', () {
      final initialY = game.currentPiece.y;
      final dropped = game.softDrop();
      if (dropped) {
        expect(game.currentPiece.y, initialY + 1);
      }
    });

    test('hard drop locks piece and increases score', () {
      final initialScore = game.score;
      game.hardDrop();
      // Hard drop awards bonus points based on drop distance
      expect(game.score, greaterThanOrEqualTo(initialScore));
      // A new piece is spawned
      expect(game.currentPiece.y, 0);
    });

    test('clearing a line updates lines and score', () {
      // Fill the bottom row except for 4 cells, then drop an I-piece
      for (var c = 0; c < TetrisGame.colCount; c++) {
        game.board[TetrisGame.rowCount - 1][c] = TetrominoType.o;
      }
      // Force line clearing directly
      // Trigger hard drop to lock a piece and process line clear
      game.hardDrop();
      // Since bottom row was completely full, at least 1 line was cleared!
      expect(game.lines, greaterThanOrEqualTo(1));
      expect(game.score, greaterThan(0));
    });

    test('restart resets the board and state', () {
      game.hardDrop();
      game.hardDrop();
      game.restart();

      expect(game.score, 0);
      expect(game.lines, 0);
      expect(game.level, 1);
      expect(game.isOver, isFalse);
      expect(game.isPaused, isFalse);
    });
  });
}
