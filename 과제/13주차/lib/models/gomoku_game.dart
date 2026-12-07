/// A stone color.
enum Stone {
  /// The stone that moves first.
  black,

  /// The stone that moves second.
  white;

  /// The color of the other player.
  Stone get opponent => this == black ? white : black;
}

/// The state and rules of a gomoku game.
///
/// Five or more stones in a row win, and there are no forbidden moves.
class GomokuGame {
  /// The number of lines on each side of the board.
  static const int size = 15;

  static const int _winLength = 5;
  static const List<(int, int)> _directions = [(0, 1), (1, 0), (1, 1), (1, -1)];

  final List<List<Stone?>> _board = List.generate(
    size,
    (_) => List<Stone?>.filled(size, null),
  );
  final List<(int, int)> _moves = [];
  Stone _turn = Stone.black;
  Stone? _winner;

  /// The player who moves next.
  Stone get turn => _turn;

  /// The winner, or `null` if nobody has won.
  Stone? get winner => _winner;

  /// The most recent move, or `null` if the board is empty.
  (int, int)? get lastMove => _moves.lastOrNull;

  /// The number of stones on the board.
  int get moveCount => _moves.length;

  /// Whether the board filled up without a winner.
  bool get isDraw => _winner == null && _moves.length == size * size;

  /// Whether the game has ended.
  bool get isOver => _winner != null || isDraw;

  /// Whether a move can be taken back.
  bool get canUndo => _moves.isNotEmpty;

  /// The stone at [row] and [column], or `null` if it is empty.
  Stone? stoneAt(int row, int column) => _board[row][column];

  /// Places a stone and returns whether the move was legal.
  bool place(int row, int column) {
    if (isOver || !_isInside(row, column) || _board[row][column] != null) {
      return false;
    }
    _board[row][column] = _turn;
    _moves.add((row, column));
    if (_hasWonAt(row, column)) {
      _winner = _turn;
    }
    _turn = _turn.opponent;
    return true;
  }

  /// Takes back the last move, if there is one.
  void undo() {
    if (!canUndo) {
      return;
    }
    final (row, column) = _moves.removeLast();
    _board[row][column] = null;
    _winner = null;
    _turn = _turn.opponent;
  }

  /// Clears the board for a new game.
  void reset() {
    for (final row in _board) {
      row.fillRange(0, size, null);
    }
    _moves.clear();
    _winner = null;
    _turn = Stone.black;
  }

  bool _isInside(int row, int column) =>
      row >= 0 && row < size && column >= 0 && column < size;

  bool _hasWonAt(int row, int column) {
    for (final (dr, dc) in _directions) {
      final length =
          1 + _count(row, column, dr, dc) + _count(row, column, -dr, -dc);
      if (length >= _winLength) {
        return true;
      }
    }
    return false;
  }

  int _count(int row, int column, int dr, int dc) {
    final stone = _board[row][column];
    var count = 0;
    var r = row + dr;
    var c = column + dc;
    while (_isInside(r, c) && _board[r][c] == stone) {
      count++;
      r += dr;
      c += dc;
    }
    return count;
  }
}
