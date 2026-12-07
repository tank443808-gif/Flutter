import 'dart:math' as math;

/// The seven standard Tetromino types.
enum TetrominoType {
  /// The straight 4-block line piece (Cyan).
  i,

  /// The J-block piece with a left hook (Blue).
  j,

  /// The L-block piece with a right hook (Orange).
  l,

  /// The square 2x2 piece (Yellow).
  o,

  /// The S-shaped zigzag piece (Green).
  s,

  /// The T-shaped piece (Purple).
  t,

  /// The Z-shaped zigzag piece (Red).
  z,
}

/// A 2D coordinate representing an offset or position in the matrix.
class BlockPoint {
  /// Creates a block point at [x] (col) and [y] (row).
  const BlockPoint(this.x, this.y);

  /// The column index.
  final int x;

  /// The row index.
  final int y;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlockPoint &&
          runtimeType == other.runtimeType &&
          x == other.x &&
          y == other.y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// Represents the active falling piece.
class TetrisPiece {
  /// Creates a piece with [type], anchor position ([x], [y]), and [rotation].
  const TetrisPiece({
    required this.type,
    required this.x,
    required this.y,
    this.rotation = 0,
  });

  /// The tetromino type of the piece.
  final TetrominoType type;

  /// The column coordinate of the piece's anchor.
  final int x;

  /// The row coordinate of the piece's anchor.
  final int y;

  /// The rotation state index (0 to 3).
  final int rotation;

  /// Returns a copy of this piece with updated properties.
  TetrisPiece copyWith({TetrominoType? type, int? x, int? y, int? rotation}) {
    return TetrisPiece(
      type: type ?? this.type,
      x: x ?? this.x,
      y: y ?? this.y,
      rotation: rotation ?? this.rotation,
    );
  }

  /// Returns the four block coordinates relative to the anchor for the given [rotation].
  List<BlockPoint> get shapeOffsets {
    return _shapes[type]![rotation % 4];
  }

  /// Returns the absolute matrix positions for all four blocks of this piece.
  List<BlockPoint> get occupiedPoints {
    return shapeOffsets
        .map((offset) => BlockPoint(x + offset.x, y + offset.y))
        .toList();
  }

  static const Map<TetrominoType, List<List<BlockPoint>>> _shapes = {
    TetrominoType.i: [
      [BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(2, 1), BlockPoint(3, 1)],
      [BlockPoint(2, 0), BlockPoint(2, 1), BlockPoint(2, 2), BlockPoint(2, 3)],
      [BlockPoint(0, 2), BlockPoint(1, 2), BlockPoint(2, 2), BlockPoint(3, 2)],
      [BlockPoint(1, 0), BlockPoint(1, 1), BlockPoint(1, 2), BlockPoint(1, 3)],
    ],
    TetrominoType.j: [
      [BlockPoint(0, 0), BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(2, 1)],
      [BlockPoint(1, 0), BlockPoint(2, 0), BlockPoint(1, 1), BlockPoint(1, 2)],
      [BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(2, 1), BlockPoint(2, 2)],
      [BlockPoint(1, 0), BlockPoint(1, 1), BlockPoint(0, 2), BlockPoint(1, 2)],
    ],
    TetrominoType.l: [
      [BlockPoint(2, 0), BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(2, 1)],
      [BlockPoint(1, 0), BlockPoint(1, 1), BlockPoint(1, 2), BlockPoint(2, 2)],
      [BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(2, 1), BlockPoint(0, 2)],
      [BlockPoint(0, 0), BlockPoint(1, 0), BlockPoint(1, 1), BlockPoint(1, 2)],
    ],
    TetrominoType.o: [
      [BlockPoint(1, 0), BlockPoint(2, 0), BlockPoint(1, 1), BlockPoint(2, 1)],
      [BlockPoint(1, 0), BlockPoint(2, 0), BlockPoint(1, 1), BlockPoint(2, 1)],
      [BlockPoint(1, 0), BlockPoint(2, 0), BlockPoint(1, 1), BlockPoint(2, 1)],
      [BlockPoint(1, 0), BlockPoint(2, 0), BlockPoint(1, 1), BlockPoint(2, 1)],
    ],
    TetrominoType.s: [
      [BlockPoint(1, 0), BlockPoint(2, 0), BlockPoint(0, 1), BlockPoint(1, 1)],
      [BlockPoint(1, 0), BlockPoint(1, 1), BlockPoint(2, 1), BlockPoint(2, 2)],
      [BlockPoint(1, 1), BlockPoint(2, 1), BlockPoint(0, 2), BlockPoint(1, 2)],
      [BlockPoint(0, 0), BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(1, 2)],
    ],
    TetrominoType.t: [
      [BlockPoint(1, 0), BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(2, 1)],
      [BlockPoint(1, 0), BlockPoint(1, 1), BlockPoint(2, 1), BlockPoint(1, 2)],
      [BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(2, 1), BlockPoint(1, 2)],
      [BlockPoint(1, 0), BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(1, 2)],
    ],
    TetrominoType.z: [
      [BlockPoint(0, 0), BlockPoint(1, 0), BlockPoint(1, 1), BlockPoint(2, 1)],
      [BlockPoint(2, 0), BlockPoint(1, 1), BlockPoint(2, 1), BlockPoint(1, 2)],
      [BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(1, 2), BlockPoint(2, 2)],
      [BlockPoint(1, 0), BlockPoint(0, 1), BlockPoint(1, 1), BlockPoint(0, 2)],
    ],
  };
}

/// The core logic engine for a Tetris game.
class TetrisGame {
  /// Creates a new game instance, optionally using a custom [random] generator.
  TetrisGame({math.Random? random}) : _random = random ?? math.Random() {
    restart();
  }

  /// The number of rows on the playing board.
  static const int rowCount = 20;

  /// The number of columns on the playing board.
  static const int colCount = 10;

  final math.Random _random;

  late List<List<TetrominoType?>> _board;
  late TetrisPiece _currentPiece;
  late TetrominoType _nextPiece;

  int _score = 0;
  int _lines = 0;
  int _level = 1;
  bool _isOver = false;
  bool _isPaused = false;

  /// The current matrix grid of the board.
  List<List<TetrominoType?>> get board => _board;

  /// The active piece currently moving down.
  TetrisPiece get currentPiece => _currentPiece;

  /// The upcoming piece to be spawned next.
  TetrominoType get nextPiece => _nextPiece;

  /// The player's current score.
  int get score => _score;

  /// Total number of lines cleared.
  int get lines => _lines;

  /// The current game level.
  int get level => _level;

  /// Whether the game is over.
  bool get isOver => _isOver;

  /// Whether the game is paused.
  bool get isPaused => _isPaused;

  /// Toggles the pause state of the game.
  void togglePause() {
    if (_isOver) {
      return;
    }
    _isPaused = !_isPaused;
  }

  /// Resets the game to its initial state.
  void restart() {
    _board = List.generate(
      rowCount,
      (_) => List<TetrominoType?>.filled(colCount, null),
    );
    _score = 0;
    _lines = 0;
    _level = 1;
    _isOver = false;
    _isPaused = false;
    _nextPiece = _randomPieceType();
    _spawnNextPiece();
  }

  /// Moves the current piece left by 1 column if unobstructed.
  bool moveLeft() {
    if (_isOver || _isPaused) {
      return false;
    }
    final candidate = _currentPiece.copyWith(x: _currentPiece.x - 1);
    if (_isValidPosition(candidate)) {
      _currentPiece = candidate;
      return true;
    }
    return false;
  }

  /// Moves the current piece right by 1 column if unobstructed.
  bool moveRight() {
    if (_isOver || _isPaused) {
      return false;
    }
    final candidate = _currentPiece.copyWith(x: _currentPiece.x + 1);
    if (_isValidPosition(candidate)) {
      _currentPiece = candidate;
      return true;
    }
    return false;
  }

  /// Rotates the current piece clockwise, testing wall kicks if necessary.
  bool rotate() {
    if (_isOver || _isPaused) {
      return false;
    }
    final nextRotation = (_currentPiece.rotation + 1) % 4;
    // Standard wall kick offsets to test.
    const kickOffsets = [0, -1, 1, -2, 2];
    for (final kick in kickOffsets) {
      final candidate = _currentPiece.copyWith(
        x: _currentPiece.x + kick,
        rotation: nextRotation,
      );
      if (_isValidPosition(candidate)) {
        _currentPiece = candidate;
        return true;
      }
    }
    return false;
  }

  /// Moves the active piece down by one row (soft drop).
  ///
  /// Returns `true` if the piece moved down, or `false` if it locked in place.
  bool softDrop() {
    if (_isOver || _isPaused) {
      return false;
    }
    final candidate = _currentPiece.copyWith(y: _currentPiece.y + 1);
    if (_isValidPosition(candidate)) {
      _currentPiece = candidate;
      return true;
    }
    _lockPieceAndSpawnNext();
    return false;
  }

  /// Instantly drops the current piece to the lowest valid position and locks it.
  void hardDrop() {
    if (_isOver || _isPaused) {
      return;
    }
    final landingY = getGhostY();
    final dropDistance = landingY - _currentPiece.y;
    _currentPiece = _currentPiece.copyWith(y: landingY);
    _score += dropDistance * 2;
    _lockPieceAndSpawnNext();
  }

  /// Advances the game by one tick (downward movement).
  void tick() {
    softDrop();
  }

  /// Calculates the landing row index for the current piece.
  int getGhostY() {
    var candidateY = _currentPiece.y;
    while (_isValidPosition(_currentPiece.copyWith(y: candidateY + 1))) {
      candidateY++;
    }
    return candidateY;
  }

  TetrominoType _randomPieceType() {
    const values = TetrominoType.values;
    return values[_random.nextInt(values.length)];
  }

  void _spawnNextPiece() {
    final type = _nextPiece;
    _nextPiece = _randomPieceType();

    // Default spawn coordinates (top center)
    final spawnPiece = TetrisPiece(
      type: type,
      x: colCount ~/ 2 - 2,
      y: 0,
      rotation: 0,
    );

    if (!_isValidPosition(spawnPiece)) {
      _isOver = true;
      _currentPiece = spawnPiece;
      return;
    }
    _currentPiece = spawnPiece;
  }

  void _lockPieceAndSpawnNext() {
    for (final point in _currentPiece.occupiedPoints) {
      if (point.y >= 0 &&
          point.y < rowCount &&
          point.x >= 0 &&
          point.x < colCount) {
        _board[point.y][point.x] = _currentPiece.type;
      }
    }

    _clearCompletedLines();
    _spawnNextPiece();
  }

  void _clearCompletedLines() {
    var clearedCount = 0;

    for (var r = rowCount - 1; r >= 0; r--) {
      final isFull = _board[r].every((cell) => cell != null);
      if (isFull) {
        _board.removeAt(r);
        _board.insert(0, List<TetrominoType?>.filled(colCount, null));
        clearedCount++;
        r++; // Re-check the same row index now that rows have shifted down
      }
    }

    if (clearedCount > 0) {
      _lines += clearedCount;
      _level = 1 + (_lines ~/ 10);

      // Standard Tetris scoring multiplier
      const lineScores = [0, 100, 300, 500, 800];
      final baseScore = lineScores[clearedCount.clamp(0, 4)];
      _score += baseScore * _level;
    }
  }

  bool _isValidPosition(TetrisPiece piece) {
    for (final point in piece.occupiedPoints) {
      if (point.x < 0 || point.x >= colCount) {
        return false;
      }
      if (point.y >= rowCount) {
        return false;
      }
      if (point.y >= 0 && _board[point.y][point.x] != null) {
        return false;
      }
    }
    return true;
  }
}
