import 'package:flutter_test/flutter_test.dart';
import 'package:week13_app/models/gomoku_game.dart';

void main() {
  late GomokuGame game;
  setUp(() => game = GomokuGame());

  // Plays black on [line]; white's scattered replies never form a line.
  void playBlack(List<(int, int)> line) {
    for (var i = 0; i < line.length; i++) {
      expect(game.place(line[i].$1, line[i].$2), isTrue);
      if (!game.isOver) {
        expect(game.place(14, i * 2), isTrue);
      }
    }
  }

  test('alternates turns starting with black', () {
    expect(game.turn, Stone.black);
    game.place(7, 7);
    expect(game.stoneAt(7, 7), Stone.black);
    expect(game.turn, Stone.white);
  });

  test('rejects occupied and outside points', () {
    game.place(7, 7);
    expect(game.place(7, 7), isFalse);
    expect(game.place(-1, 0), isFalse);
    expect(game.place(0, 15), isFalse);
    expect(game.moveCount, 1);
  });

  for (final (name, dr, dc) in [
    ('horizontal', 0, 1),
    ('vertical', 1, 0),
    ('diagonal', 1, 1),
    ('anti-diagonal', 1, -1),
  ]) {
    test('detects a $name win', () {
      playBlack([for (var i = 0; i < 5; i++) (2 + i * dr, 7 + i * dc)]);
      expect(game.winner, Stone.black);
      expect(game.place(0, 0), isFalse);
    });
  }

  test('four in a row does not win', () {
    playBlack([for (var i = 0; i < 4; i++) (2, i)]);
    expect(game.winner, isNull);
  });

  test('white can win', () {
    for (var i = 0; i < 5; i++) {
      game.place(14, i * 2);
      game.place(3, i);
    }
    expect(game.winner, Stone.white);
  });

  test('undo reverts a win and restores the turn', () {
    playBlack([for (var i = 0; i < 5; i++) (2, i)]);
    game.undo();
    expect(game.winner, isNull);
    expect(game.turn, Stone.black);
    expect(game.stoneAt(2, 4), isNull);
  });

  test('a full board without five is a draw', () {
    final black = <(int, int)>[];
    final white = <(int, int)>[];
    for (var r = 0; r < 15; r++) {
      for (var c = 0; c < 15; c++) {
        ((c + 2 * r) % 4 < 2 ? black : white).add((r, c));
      }
    }
    expect(black.length, white.length + 1);
    for (var i = 0; i < black.length; i++) {
      game.place(black[i].$1, black[i].$2);
      if (i < white.length) {
        game.place(white[i].$1, white[i].$2);
      }
    }
    expect(game.isDraw, isTrue);
  });

  test('reset clears the game', () {
    game.place(7, 7);
    game.reset();
    expect(game.moveCount, 0);
    expect(game.lastMove, isNull);
    expect(game.turn, Stone.black);
  });
}
