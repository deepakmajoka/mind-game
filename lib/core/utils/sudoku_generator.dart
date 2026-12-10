import 'dart:math';

/// Supported Sudoku board dimensions and difficulty presets.
enum SudokuMode {
  quick6x6,
  classic9x9,
}

extension SudokuModeConfig on SudokuMode {
  int get size => this == SudokuMode.quick6x6 ? 6 : 9;
  int get boxRows => this == SudokuMode.quick6x6 ? 2 : 3;
  int get boxCols => 3;
  String get label =>
      this == SudokuMode.quick6x6 ? 'Quick 6×6' : 'Classic 9×9';

  int get targetRemovals => this == SudokuMode.quick6x6 ? 19 : 44;
}

/// Generated Sudoku board containing both the initial clues and unique solution.
class SudokuPuzzle {
  const SudokuPuzzle({
    required this.mode,
    required this.size,
    required this.boxRows,
    required this.boxCols,
    required this.initial,
    required this.solution,
  });

  final SudokuMode mode;
  final int size;
  final int boxRows;
  final int boxCols;
  final List<int> initial;
  final List<int> solution;

  bool isSolved(List<int> board) {
    if (board.length != solution.length) return false;
    for (var i = 0; i < board.length; i++) {
      if (board[i] != solution[i]) return false;
    }
    return true;
  }
}

/// Pure-Dart offline Sudoku puzzle generator and MRV backtracking solver.
abstract final class SudokuGenerator {
  static final Random _random = Random();

  /// Generates a valid, uniquely solvable [SudokuPuzzle] for [mode].
  static SudokuPuzzle generate(SudokuMode mode, {Random? random}) {
    final rng = random ?? _random;
    final size = mode.size;
    final boxRows = mode.boxRows;
    final boxCols = mode.boxCols;
    final total = size * size;

    final solved = List<int>.filled(total, 0);
    _fillBoard(solved, size, boxRows, boxCols, rng);

    final puzzle = List<int>.from(solved);
    final indices = List<int>.generate(total, (i) => i)..shuffle(rng);

    var removed = 0;
    final target = mode.targetRemovals;

    for (final idx in indices) {
      if (removed >= target) break;
      final backup = puzzle[idx];
      puzzle[idx] = 0;

      final copy = List<int>.from(puzzle);
      final count = _countSolutions(copy, size, boxRows, boxCols, limit: 2);
      if (count == 1) {
        removed++;
      } else {
        puzzle[idx] = backup;
      }
    }

    return SudokuPuzzle(
      mode: mode,
      size: size,
      boxRows: boxRows,
      boxCols: boxCols,
      initial: List<int>.unmodifiable(puzzle),
      solution: List<int>.unmodifiable(solved),
    );
  }

  /// Checks whether placing [value] at ([row], [col]) respects row, column, and box rules.
  static bool isValidPlacement(
    List<int> board,
    int size,
    int boxRows,
    int boxCols,
    int row,
    int col,
    int value,
  ) {
    for (var c = 0; c < size; c++) {
      if (board[row * size + c] == value) return false;
    }
    for (var r = 0; r < size; r++) {
      if (board[r * size + col] == value) return false;
    }

    final startRow = (row ~/ boxRows) * boxRows;
    final startCol = (col ~/ boxCols) * boxCols;
    for (var r = 0; r < boxRows; r++) {
      for (var c = 0; c < boxCols; c++) {
        if (board[(startRow + r) * size + (startCol + c)] == value) {
          return false;
        }
      }
    }
    return true;
  }

  static bool _fillBoard(
    List<int> board,
    int size,
    int boxRows,
    int boxCols,
    Random rng,
  ) {
    final nextCell = _findBestEmptyCell(board, size, boxRows, boxCols);
    if (nextCell == null) return true;
    final (idx, candidates) = nextCell;
    if (candidates.isEmpty) return false;

    candidates.shuffle(rng);
    final row = idx ~/ size;
    final col = idx % size;

    for (final digit in candidates) {
      if (isValidPlacement(board, size, boxRows, boxCols, row, col, digit)) {
        board[idx] = digit;
        if (_fillBoard(board, size, boxRows, boxCols, rng)) {
          return true;
        }
        board[idx] = 0;
      }
    }
    return false;
  }

  static int _countSolutions(
    List<int> board,
    int size,
    int boxRows,
    int boxCols, {
    required int limit,
  }) {
    final nextCell = _findBestEmptyCell(board, size, boxRows, boxCols);
    if (nextCell == null) return 1;
    final (idx, candidates) = nextCell;
    if (candidates.isEmpty) return 0;

    var solutions = 0;
    for (final digit in candidates) {
      board[idx] = digit;
      solutions += _countSolutions(board, size, boxRows, boxCols, limit: limit);
      board[idx] = 0;
      if (solutions >= limit) return solutions;
    }
    return solutions;
  }

  /// MRV heuristic: selects the empty cell with the fewest valid candidates.
  static (int, List<int>)? _findBestEmptyCell(
    List<int> board,
    int size,
    int boxRows,
    int boxCols,
  ) {
    int? bestIdx;
    List<int>? bestCandidates;

    for (var i = 0; i < board.length; i++) {
      if (board[i] != 0) continue;
      final row = i ~/ size;
      final col = i % size;
      final candidates = <int>[];
      for (var d = 1; d <= size; d++) {
        if (isValidPlacement(board, size, boxRows, boxCols, row, col, d)) {
          candidates.add(d);
        }
      }
      if (candidates.isEmpty) return (i, candidates);
      if (bestCandidates == null || candidates.length < bestCandidates.length) {
        bestIdx = i;
        bestCandidates = candidates;
        if (candidates.length == 1) break;
      }
    }

    if (bestIdx == null || bestCandidates == null) return null;
    return (bestIdx, bestCandidates);
  }
}
